// The characters of the game in a page: reads a rig exported by the project (a .glb with the six R6 bones) and lets the
// six blocks of a pose drive it. Several bodies can share one rig.
import * as THREE from './three.module.min.js';

const PARTS = ['Torso', 'Head', 'RightArm', 'LeftArm', 'RightLeg', 'LeftLeg'];
const BONES = { Torso: 'Torso', Head: 'Head', RightArm: 'Right Arm', LeftArm: 'Left Arm', RightLeg: 'Right Leg', LeftLeg: 'Left Leg' };
const REST = { Torso: [0, 3, 0], Head: [0, 4.5, 0], RightArm: [1.5, 3, 0], LeftArm: [-1.5, 3, 0], RightLeg: [.5, 1, 0], LeftLeg: [-.5, 1, 0] };
const ARRAY = { 5120: Int8Array, 5121: Uint8Array, 5122: Int16Array, 5123: Uint16Array, 5125: Uint32Array, 5126: Float32Array };
const WIDTH = { SCALAR: 1, VEC2: 2, VEC3: 3, VEC4: 4, MAT4: 16 };

export async function loadRig(url) {
	const file = await fetch(url).then(r => r.arrayBuffer()), head = new DataView(file).getUint32(12, true);
	const doc = JSON.parse(new TextDecoder().decode(new Uint8Array(file, 20, head))), bin = 28 + head;
	const read = n => {
		const a = doc.accessors[n], v = doc.bufferViews[a.bufferView], T = ARRAY[a.componentType], w = WIDTH[a.type];
		const from = bin + (v.byteOffset ?? 0) + (a.byteOffset ?? 0), step = v.byteStride ?? 0;
		if (!step || step === w * T.BYTES_PER_ELEMENT) return new T(file.slice(from, from + a.count * w * T.BYTES_PER_ELEMENT));
		const out = new T(a.count * w);
		for (let i = 0; i < a.count; i++) out.set(new T(file.slice(from + i * step, from + i * step + w * T.BYTES_PER_ELEMENT)), i * w);
		return out;
	};
	const pictures = await Promise.all((doc.images ?? []).map(async i => {
		const v = doc.bufferViews[i.bufferView], at = bin + (v.byteOffset ?? 0);
		return createImageBitmap(new Blob([file.slice(at, at + v.byteLength)], { type: i.mimeType }));
	}));
	const paints = (doc.materials ?? []).map(m => {
		const p = m.pbrMetallicRoughness ?? {}, slot = p.baseColorTexture, out = new THREE.MeshStandardMaterial({ roughness: .82, metalness: 0, side: m.doubleSided ? THREE.DoubleSide : THREE.FrontSide });
		if (p.baseColorFactor) out.color.setRGB(...p.baseColorFactor.slice(0, 3));
		if (slot) {
			const t = (out.map = new THREE.Texture(pictures[doc.textures[slot.index].source]));
			t.flipY = false;
			t.colorSpace = THREE.SRGBColorSpace;
			t.wrapS = t.wrapT = THREE.RepeatWrapping;
			t.anisotropy = 4;
			t.needsUpdate = true;
		}
		if (m.alphaMode && m.alphaMode !== 'OPAQUE') out.alphaTest = .4;
		return out;
	});
	const joints = doc.skins[0].joints.map(n => doc.nodes[n].name), pieces = [];
	for (const m of doc.meshes) for (const p of m.primitives) {
		const g = new THREE.BufferGeometry(), a = p.attributes;
		g.setAttribute('position', new THREE.BufferAttribute(read(a.POSITION), 3));
		if (a.NORMAL !== undefined) g.setAttribute('normal', new THREE.BufferAttribute(read(a.NORMAL), 3));
		if (a.TEXCOORD_0 !== undefined) g.setAttribute('uv', new THREE.BufferAttribute(read(a.TEXCOORD_0), 2));
		g.setAttribute('skinIndex', new THREE.BufferAttribute(read(a.JOINTS_0), 4));
		g.setAttribute('skinWeight', new THREE.BufferAttribute(read(a.WEIGHTS_0), 4));
		if (p.indices !== undefined) g.setIndex(new THREE.BufferAttribute(read(p.indices), 1));
		if (a.NORMAL === undefined) g.computeVertexNormals();
		pieces.push([g, paints[p.material ?? 0], m.name]);
	}
	// the file looks to +z, the poses look to -z; a small rig is the same body made smaller
	const size = doc.nodes.find(n => n.name === 'HumanoidRootPart').translation[1] / 3;
	const top = Math.max(...pieces.map(([g]) => (g.computeBoundingBox(), g.boundingBox.max.y)));
	return { joints, pieces, size, top };
}

export function body(rig) {
	const group = new THREE.Group(), bones = rig.joints.map(() => new THREE.Bone()), one = new THREE.Matrix4();
	const skeleton = new THREE.Skeleton(bones, bones.map(() => new THREE.Matrix4()));
	for (const b of bones) b.matrixWorldAutoUpdate = b.matrixAutoUpdate = false;
	for (const [g, m, name] of rig.pieces) {
		const o = new THREE.SkinnedMesh(g, m);
		o.name = name;
		o.bind(skeleton, one);
		o.bindMode = 'detached';
		o.frustumCulled = false;
		o.castShadow = o.receiveShadow = true;
		group.add(o);
	}
	const k = rig.size, grow = new THREE.Matrix4().makeScale(k, k, k), back = {};
	for (const p of PARTS) back[p] = new THREE.Matrix4().makeTranslation(...REST[p].map(v => -v)).multiply(new THREE.Matrix4().makeRotationY(Math.PI)).multiply(new THREE.Matrix4().makeScale(1 / k, 1 / k, 1 / k));
	const at = PARTS.map(p => rig.joints.indexOf(BONES[p])), root = rig.joints.indexOf('HumanoidRootPart');
	const parts = Object.fromEntries(PARTS.map(p => [p, new THREE.Matrix4()])), place = new THREE.Matrix4();
	return {
		group, parts, size: k, top: rig.top,
		// pose: the six blocks; x, z, turn (degrees): where this body stands
		set(pose, x = 0, z = 0, turn = 0) {
			place.makeRotationY((turn * Math.PI) / 180).setPosition(x, 0, z).multiply(grow);
			PARTS.forEach((p, i) => {
				parts[p].copy(place).multiply(pose[p]);
				bones[at[i]].matrixWorld.copy(parts[p]).multiply(back[p]);
			});
			if (root >= 0) bones[root].matrixWorld.copy(bones[at[0]].matrixWorld);
		},
	};
}
