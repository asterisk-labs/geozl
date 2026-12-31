// C uses integer handles for browser objects. The page awaits settled before
// asking C to report queued failures.

addToLibrary({
  $geozlWebgpu: {
    // Split X dispatches at WebGPU's workgroup limit.
    GROUPS: 65535,
    PARTS: 256,
    // Dynamic uniform offsets must align to this boundary.
    ALIGNMENT: 256,

    devices: [],
    things: new Map(),
    next: 1,

    addDevice(device, modules) {
      if (!device.features.has('subgroups')) {
        throw new Error("GeoZL needs a GPUDevice with the feature 'subgroups'");
      }
      const {subgroupMinSize: least, subgroupMaxSize: most} = device.adapterInfo;
      if (least > 32 || most < 32) {
        throw new Error(`GeoZL needs groups of 32 threads, and this GPU has them of ${least} to ${most}`);
      }
      if (least !== most && !device.features.has('subgroup-size-control')) {
        throw new Error(
          `GeoZL needs a GPUDevice with the feature 'subgroup-size-control', because this GPU has groups of ${least} to ${most} threads`,
        );
      }
      // Each part needs its first global group index.
      const base = device.createBuffer({
        size: this.PARTS * this.ALIGNMENT,
        usage: GPUBufferUsage.UNIFORM,
        mappedAtCreation: true,
      });
      const words = new Uint32Array(base.getMappedRange());
      for (let part = 0; part < this.PARTS; ++part) {
        words[(part * this.ALIGNMENT) / 4] = part * this.GROUPS;
      }
      base.unmap();
      const baseLayout = this.createLayout(device, [{binding: 0, type: 'uniform', hasDynamicOffset: true}]);
      const baseGroup = device.createBindGroup({
        layout: baseLayout,
        entries: [{binding: 0, resource: {buffer: base, size: 16}}],
      });
      // The device may outlive its decoders, so device.lost holds only this.
      const lost = {text: ''};
      device.lost.then(({message}) => (lost.text = `the GPU was lost. ${message}`));
      const entry = {device, modules, choose: least !== most, base, baseLayout, baseGroup, programs: {}, last: null, lost};
      entry.probe = this.probe(entry);
      return this.devices.push(entry) - 1;
    },

    removeDevice(index) {
      this.devices[index].base.destroy();
      delete this.devices[index];
    },

    async built(index) {
      const programs = await Promise.all(Object.values(this.devices[index].programs));
      const failed = programs.find(({error}) => error);
      if (failed) throw new Error(failed.error);
    },

    // Counts the threads that are not the lane that the kernels expect.
    probeCode: (sizes) => `enable subgroups;
@group(0) @binding(0) var<storage, read_write> wrong : atomic<u32>;
fn check(thread : u32, lane : u32) {
  let first = subgroupBroadcastFirst(thread);
  if (lane != thread % 32 || first != thread - lane) { atomicAdd(&wrong, 1); }
}
${sizes
  .map(
    (size) => `// probe${size} 0w
@compute @workgroup_size(${size})
fn probe${size}(@builtin(local_invocation_id) id : vec3u, @builtin(subgroup_invocation_id) lane : u32) {
  check(id.x, lane);
}`,
  )
  .join('\n')}`,

    // The kernels take thread x of a group as lane x % 32 of its subgroup. WGSL
    // does not promise it, and on a GPU that does otherwise the pixels are wrong.
    // So try it in groups of every size that they use.
    async probe(entry) {
      const groups = Object.values(entry.modules).flatMap((code) => [...code.matchAll(/@workgroup_size\((\d+)/g)]);
      const sizes = [...new Set(groups.map(([, size]) => size))];
      const kernels = sizes.map((size) => `probe${size}`);
      const modules = {probe: this.probeCode(sizes)};
      const {STORAGE, COPY_SRC} = GPUBufferUsage;
      const wrong = this.createBuffer(entry.device, 4, STORAGE | COPY_SRC);
      const batch = {copies: [], said: [], error: ''};
      try {
        const ready = this.build({...entry, modules}, 'probe', kernels);
        const binding = {thing: wrong, offset: 0, size: 4, host: true};
        const dispatches = kernels.map((_, kernel) => ({kernel, x: 64, y: 1}));
        await this.send(batch, null, {entry, ready}, [binding], dispatches);
        const error = (await Promise.all(batch.said)).find(Boolean);
        if (error) throw new Error(error);
        const [{reader}] = batch.copies;
        await reader.mapAsync(GPUMapMode.READ);
        const [count] = new Uint32Array(reader.getMappedRange());
        if (count === 0) return {error: ''};
        return {error: 'GeoZL needs the lanes of a group in the order of its threads, and this GPU has another order'};
      } catch (error) {
        return {error: await this.reason(entry, error)};
      } finally {
        for (const {reader} of batch.copies) reader?.destroy();
        wrong.buffer?.destroy();
      }
    },

    async settled(index) {
      await this.devices[index].last?.end;
    },

    add(thing) {
      this.things.set(this.next, thing);
      return this.next++;
    },

    addBuffer(index, buffer, said = '') {
      return this.add({entry: this.devices[index], buffer, bytes: buffer.size, said, free() {}});
    },

    free(number) {
      this.things.get(number)?.free();
      this.things.delete(number);
    },

    fail(text, error, capacity) {
      if (error) stringToUTF8(text, Number(error), Number(capacity));
      return 0;
    },

    // Error scopes catch failures that WebGPU reports after the call.
    watch(device, work) {
      const scopes = ['validation', 'internal', 'out-of-memory'];
      scopes.forEach((scope) => device.pushErrorScope(scope));
      let value;
      let thrown;
      try {
        value = work();
      } catch (error) {
        thrown = error;
      }
      const said = Promise.all(scopes.map(() => device.popErrorScope())).then(
        (errors) => (thrown ?? errors.find(Boolean))?.message ?? '',
        (error) => error.message,
      );
      return {value, said};
    },

    createBuffer(device, size, usage) {
      const {value, said} = this.watch(device, () => device.createBuffer({size, usage}));
      return {buffer: value, said};
    },

    createLayout: (device, bindings) =>
      device.createBindGroupLayout({
        entries: bindings.map(({binding, ...buffer}) => ({binding, visibility: GPUShaderStage.COMPUTE, buffer})),
      }),

    // Each module starts with the bindings of its kernels, as in "// store 0r 1w 12u".
    // Emscripten 4.0.19 adds leading spaces to the binding comments of probeCode.
    async build({device, modules, choose, baseLayout}, name, kernels) {
      const types = {r: 'read-only-storage', w: 'storage', u: 'uniform'};
      const bindings = {};
      let code = modules[name];
      for (const [, kernel, list] of code.matchAll(/^ *\/\/ (\w+)((?: \d+[rwu])+)$/gm)) {
        bindings[kernel] = list.trim().split(' ').map((use) => ({binding: parseInt(use, 10), type: types[use.at(-1)]}));
      }
      if (choose && code.includes('enable subgroups;')) {
        code = `enable subgroup_size_control;\n${code.replaceAll('@compute', '@compute @subgroup_size(32)')}`;
      }
      const module = device.createShaderModule({code, label: `geozl ${name}`});
      return Promise.all(
        kernels.map(async (kernel) => {
          const layout = this.createLayout(device, bindings[kernel]);
          const pipeline = await device.createComputePipelineAsync({
            layout: device.createPipelineLayout({bindGroupLayouts: [layout, baseLayout]}),
            compute: {module, entryPoint: kernel},
          });
          return {pipeline, layout, bindings: bindings[kernel]};
        }),
      );
    },

    // Reuse staged bytes across batches. Give writable staging its own buffer.
    upload(device, staging, {offset, size, host}) {
      let piece = staging.pieces.get(offset);
      if (piece === undefined) {
        piece = {buffer: staging.buffer, at: offset, sent: 0, said: ''};
        if (host) {
          const {STORAGE, COPY_SRC, COPY_DST} = GPUBufferUsage;
          Object.assign(piece, this.createBuffer(device, size, STORAGE | COPY_SRC | COPY_DST), {at: 0, own: true});
        }
        staging.pieces.set(offset, piece);
      }
      if (size > piece.sent) {
        const from = staging.data + offset + piece.sent;
        device.queue.writeBuffer(piece.buffer, piece.at + piece.sent, HEAPU8, from, size - piece.sent);
        piece.sent = size;
      }
      return piece;
    },

    leave(staging) {
      if (--staging.users !== 0) return;
      for (const {buffer, own} of staging.pieces.values()) if (own) buffer.destroy();
      staging.pieces.clear();
    },

    submit(program, bindings, dispatches) {
      const stagings = new Set(bindings.map(({thing}) => thing).filter((thing) => thing.pieces));
      for (const staging of stagings) ++staging.users;
      const batch = {
        copies: [],
        said: [],
        error: '',
        done: false,
        dropped: false,
        free: () => {
          batch.dropped = true;
          for (const staging of stagings) this.leave(staging);
        },
      };
      const {entry} = program;
      const previous = entry.last;
      batch.sent = this.send(batch, previous, program, bindings, dispatches);
      batch.end = this.finish(batch, previous, entry);
      entry.last = batch;
      return this.add(batch);
    },

    // A batch may read the output of the previous batch.
    async send(batch, previous, {entry, ready}, bindings, dispatches) {
      await previous?.sent;
      const kernels = await ready;
      if (kernels.error) batch.error = kernels.error;
      if (kernels.error || batch.dropped) return;
      const {device, baseGroup} = entry;
      const work = this.watch(device, () => {
        const resources = bindings.map((binding) => {
          const {thing, offset, size, host} = binding;
          const piece = thing.pieces ? this.upload(device, thing, binding) : {buffer: thing.buffer, at: offset};
          batch.said.push(thing.said, piece.said);
          if (host) batch.copies.push({buffer: piece.buffer, size, host});
          return {buffer: piece.buffer, offset: piece.at, size};
        });
        const encoder = device.createCommandEncoder();
        const pass = encoder.beginComputePass();
        for (const {kernel, x, y} of dispatches) {
          const {pipeline, layout, bindings: uses} = kernels[kernel];
          const entries = uses.map(({binding, type}) => ({
            binding,
            resource: type === 'uniform' ? {...resources[binding], size: 16} : resources[binding],
          }));
          pass.setPipeline(pipeline);
          pass.setBindGroup(0, device.createBindGroup({layout, entries}));
          for (let part = 0; part * this.GROUPS < x; ++part) {
            pass.setBindGroup(1, baseGroup, [part * this.ALIGNMENT]);
            pass.dispatchWorkgroups(Math.min(x - part * this.GROUPS, this.GROUPS), y);
          }
        }
        pass.end();
        for (const copy of batch.copies) {
          copy.reader = device.createBuffer({size: copy.size, usage: GPUBufferUsage.MAP_READ | GPUBufferUsage.COPY_DST});
          encoder.copyBufferToBuffer(copy.buffer, 0, copy.reader, 0, copy.size);
        }
        device.queue.submit([encoder.finish()]);
      });
      batch.said.push(work.said);
    },

    // A readback can fail a moment before the device says that it was lost.
    async reason({device, lost}, {message}) {
      await Promise.race([device.lost, new Promise((resolve) => setTimeout(resolve, 100))]);
      return lost.text || message;
    },

    // Wait for earlier readbacks before copying into shared host memory.
    async finish(batch, previous, entry) {
      await batch.sent;
      const errors = await Promise.all(batch.said);
      const first = batch.error || errors.find(Boolean) || '';
      batch.error = first;
      for (const {reader, host, size} of batch.copies) {
        try {
          if (batch.error === '') await reader.mapAsync(GPUMapMode.READ);
          await previous?.end;
          if (batch.error === '' && !batch.dropped) HEAPU8.set(new Uint8Array(reader.getMappedRange()), host);
        } catch (error) {
          batch.error = await this.reason(entry, error);
        }
        reader?.destroy();
      }
      await previous?.end;
      // GPU loss can reject mapAsync. Report it without hiding earlier errors.
      const {text} = entry.lost;
      if (text) batch.error = first ? `${first}, and ${text}` : text;
      batch.done = true;
    },
  },

  geozl_webgpu_program__deps: ['$geozlWebgpu', '$UTF8ToString', '$stringToUTF8'],
  geozl_webgpu_program__sig: 'iipppipp',
  geozl_webgpu_program: (device, name, nameSize, kernels, count, error, capacity) => {
    const entry = geozlWebgpu.devices[device];
    if (entry === undefined) return geozlWebgpu.fail(`there is no WebGPU device ${device}`, error, capacity);
    const key = UTF8ToString(name, Number(nameSize));
    if (entry.programs[key] === undefined) {
      const texts = {{{ MEMORY64 ? 'HEAPU64' : 'HEAPU32' }}};
      const at = Number(kernels) / {{{ POINTER_SIZE }}};
      const names = Array.from(texts.subarray(at, at + count), (text) => UTF8ToString(Number(text)));
      const program = geozlWebgpu
        .build(entry, key, names)
        .catch(({message}) => ({error: `cannot build the program ${key}. ${message}`}));
      // No program runs on a GPU that fails the probe.
      entry.programs[key] = Promise.all([program, entry.probe]).then((all) => all.find(({error}) => error) ?? program);
    }
    return geozlWebgpu.add({entry, ready: entry.programs[key], free() {}});
  },

  geozl_webgpu_limit__deps: ['$geozlWebgpu'],
  geozl_webgpu_limit__sig: 'di',
  geozl_webgpu_limit: (device) => {
    const {maxBufferSize, maxStorageBufferBindingSize} = geozlWebgpu.devices[device].device.limits;
    return Math.min(maxBufferSize, maxStorageBufferBindingSize);
  },

  geozl_webgpu_staging__deps: ['$geozlWebgpu'],
  geozl_webgpu_staging__sig: 'iipd',
  geozl_webgpu_staging: (device, data, bytes) => {
    const entry = geozlWebgpu.devices[device];
    const {STORAGE, UNIFORM, COPY_DST} = GPUBufferUsage;
    const {buffer, said} = geozlWebgpu.createBuffer(entry.device, bytes, STORAGE | UNIFORM | COPY_DST);
    // Keep staging alive until every queued batch has used it.
    return geozlWebgpu.add({
      buffer,
      said,
      data: Number(data),
      pieces: new Map(),
      users: 0,
      free: () => buffer?.destroy(),
    });
  },

  geozl_webgpu_memory__deps: ['$geozlWebgpu'],
  geozl_webgpu_memory__sig: 'iid',
  geozl_webgpu_memory: (device, bytes) => {
    const entry = geozlWebgpu.devices[device];
    const {STORAGE, COPY_SRC, COPY_DST} = GPUBufferUsage;
    const {buffer, said} = geozlWebgpu.createBuffer(entry.device, bytes, STORAGE | COPY_SRC | COPY_DST);
    return geozlWebgpu.add({entry, buffer, bytes, said, free: () => buffer?.destroy()});
  },

  geozl_webgpu_memory_size__deps: ['$geozlWebgpu'],
  geozl_webgpu_memory_size__sig: 'dii',
  geozl_webgpu_memory_size: (device, number) => {
    const memory = geozlWebgpu.things.get(number);
    return memory?.entry === geozlWebgpu.devices[device] ? (memory.bytes ?? 0) : 0;
  },

  geozl_webgpu_submit__deps: ['$geozlWebgpu'],
  geozl_webgpu_submit__sig: 'iipipi',
  geozl_webgpu_submit: (program, bindings, bindingCount, dispatches, dispatchCount) => {
    const rows = (heap, at, count) => Array.from({length: count}, (_, i) => heap.subarray(at + 4 * i, at + 4 * i + 4));
    return geozlWebgpu.submit(
      geozlWebgpu.things.get(program),
      rows(HEAPF64, Number(bindings) / 8, bindingCount).map(([number, offset, size, host]) => ({
        thing: geozlWebgpu.things.get(number),
        offset,
        size,
        host,
      })),
      rows(HEAPU32, Number(dispatches) / 4, dispatchCount).map(([kernel, x, y]) => ({kernel, x, y})),
    );
  },

  geozl_webgpu_result__deps: ['$geozlWebgpu', '$stringToUTF8'],
  geozl_webgpu_result__sig: 'iipp',
  geozl_webgpu_result: (number, error, capacity) => {
    const batch = geozlWebgpu.things.get(number);
    const text = batch.done ? batch.error : 'the GPU has not finished, await geozlWebgpu.settled first';
    if (text) geozlWebgpu.fail(text, error, capacity);
    return text ? 1 : 0;
  },

  geozl_webgpu_free__deps: ['$geozlWebgpu'],
  geozl_webgpu_free__sig: 'vi',
  geozl_webgpu_free: (number) => geozlWebgpu.free(number),
});
