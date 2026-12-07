import '@babylonjs/core/Engines/Extensions/engine.rawTexture'
import { DirectionalLight } from '@babylonjs/core/Lights/directionalLight'
import { HemisphericLight } from '@babylonjs/core/Lights/hemisphericLight'
import { PointLight } from '@babylonjs/core/Lights/pointLight'
import { StandardMaterial } from '@babylonjs/core/Materials/standardMaterial'
import { RawTexture } from '@babylonjs/core/Materials/Textures/rawTexture'
import { Texture } from '@babylonjs/core/Materials/Textures/texture'
import { Color3, Color4 } from '@babylonjs/core/Maths/math.color'
import { Vector3, Vector4 } from '@babylonjs/core/Maths/math.vector'
import { CreateBox } from '@babylonjs/core/Meshes/Builders/boxBuilder'
import { CreateCylinder } from '@babylonjs/core/Meshes/Builders/cylinderBuilder'
import { CreateGround } from '@babylonjs/core/Meshes/Builders/groundBuilder'
import { CreatePlane } from '@babylonjs/core/Meshes/Builders/planeBuilder'
import { CreateSphere } from '@babylonjs/core/Meshes/Builders/sphereBuilder'
import { Mesh } from '@babylonjs/core/Meshes/mesh'
import { VertexData } from '@babylonjs/core/Meshes/mesh.vertexData'
import { ParticleSystem } from '@babylonjs/core/Particles/particleSystem'
import { Scene } from '@babylonjs/core/scene'

export type Obstacle = { x: number; z: number; halfWidth: number; halfDepth: number }
export type Courtyard = {
  obstacles: Obstacle[]
  bounds: { minX: number; maxX: number; minZ: number; maxZ: number }
  spawn: { x: number; z: number }
  dragonPerch: { x: number; z: number }
}

type RGB = readonly [number, number, number]
type StoneStyle = 'wall' | 'wood' | 'cloth' | 'rough'
const color = Color3.FromHexString
const TAU = Math.PI * 2

function noise(x: number, y: number, seed: number): number {
  const n = Math.sin(x * 127.1 + y * 311.7 + seed * 74.7) * 43758.5453
  return n - Math.floor(n)
}

function textureFromPixels(
  scene: Scene, name: string, width: number, height: number,
  pixel: (x: number, y: number) => readonly [number, number, number, number],
): RawTexture {
  const bytes = new Uint8Array(width * height * 4)
  for (let y = 0; y < height; y++) {
    for (let x = 0; x < width; x++) bytes.set(pixel(x, y), (y * width + x) * 4)
  }
  const texture = RawTexture.CreateRGBATexture(bytes, width, height, scene, true, false, Texture.TRILINEAR_SAMPLINGMODE)
  texture.name = name
  texture.anisotropicFilteringLevel = 4
  return texture
}

function stoneTexture(scene: Scene, name: string, base: RGB, style: StoneStyle): RawTexture {
  const size = 256
  const texture = textureFromPixels(scene, name, size, size, (x, y) => {
    const isWood = style === 'wood'
    const isCloth = style === 'cloth'
    const isWall = style === 'wall'
    const width = isWood ? 32 : isWall ? 64 : 64
    const height = isWall ? 32 : 64
    const row = Math.floor(y / height)
    const horizontal = x + (isWall ? (row % 2) * (width / 2) : 0)
    const column = Math.floor(horizontal / width)
    const seamX = Math.min(horizontal % width, width - horizontal % width)
    const seamY = Math.min(y % height, height - y % height)
    const border = isWood ? seamX : Math.min(seamX, seamY)
    const grain = (noise(x, y, 1) - 0.5) * 16
    const cloud = (noise(Math.floor(x / 8), Math.floor(y / 8), 2) - 0.5) * 7
    const coarse = (noise(column % (size / width), row, 3) - 0.5) * 39
    const streak = isWood ? (noise(x, Math.floor(y / 32), 5) - 0.5) * 26 : 0
    const woven = isCloth ? (x % 3 === 0 || y % 5 === 0 ? -8 : 3) : 0
    const joints = (isCloth || style === 'rough') ? 0 : border < 2 ? -38 : border < 4 ? 15 : 0
    const shade = grain + cloud + streak + woven + joints + (style === 'rough' || isCloth ? 0 : coarse)
    const [red, green, blue] = base.map((channel) => Math.max(0, Math.min(255, channel + shade)))
    return [red, green, blue, 255]
  })
  texture.wrapU = Texture.WRAP_ADDRESSMODE
  texture.wrapV = Texture.WRAP_ADDRESSMODE
  return texture
}

function surface(scene: Scene, name: string, diffuse: string, texture?: Texture): StandardMaterial {
  const material = new StandardMaterial(name, scene)
  material.diffuseColor = color(diffuse)
  material.specularColor = new Color3(0.08, 0.09, 0.1)
  material.specularPower = 30
  material.maxSimultaneousLights = 2
  if (texture) material.diffuseTexture = texture
  return material
}

function luminous(scene: Scene, name: string, tone: string): StandardMaterial {
  const material = new StandardMaterial(name, scene)
  material.disableLighting = true
  material.emissiveColor = color(tone)
  material.specularColor = Color3.Black()
  return material
}

function makeMasonry(scene: Scene) {
  const groups = new Map<StandardMaterial, Mesh[]>()

  function retain(mesh: Mesh, material: StandardMaterial) {
    const group = groups.get(material) ?? []
    if (!groups.has(material)) groups.set(material, group)
    mesh.material = material
    mesh.isPickable = false
    group.push(mesh)
    return mesh
  }

  function box(
    material: StandardMaterial, x: number, y: number, z: number,
    width: number, height: number, depth: number, yaw = 0, roll = 0,
  ) {
    const tile = (u: number, v: number) => new Vector4(0, 0, u / 2.7, v / 2.7)
    const faceUV = [tile(width, height), tile(width, height), tile(depth, height), tile(depth, height), tile(width, depth), tile(width, depth)]
    const mesh = retain(CreateBox('masonry', { width, height, depth, faceUV }, scene), material)
    mesh.position.set(x, y, z)
    mesh.rotation.set(0, yaw, roll)
    return mesh
  }

  function finish() {
    for (const [material, group] of groups) {
      const mesh = Mesh.MergeMeshes(group, true, true)
      if (!mesh) continue
      mesh.name = `courtyard · ${material.name}`
      mesh.isPickable = false
      mesh.freezeWorldMatrix()
    }
  }

  return { box, retain, finish }
}

function atmosphere(scene: Scene) {
  scene.clearColor = Color4.FromHexString('#202731ff')
  scene.fogMode = Scene.FOGMODE_EXP2
  scene.fogColor = color('#465167')
  scene.fogDensity = 0.0075
  scene.skipPointerMovePicking = true

  const skyTexture = textureFromPixels(scene, 'clouded night', 512, 256, (x, y) => {
    const elevation = 1 - y / 255
    const horizon = Math.exp(-Math.pow((elevation - 0.51) / 0.18, 2))
    const longitude = x / 512 * TAU
    const bands = Math.sin(x / 12 + y / 16) + Math.sin(x / 29 - y / 9) + Math.sin(x / 8 + Math.sin(y / 10) * 3)
    const cloud = Math.max(0, bands * 0.27) * (horizon * 16 + 3)
    const moonGlow = Math.max(0, Math.cos(longitude + 0.6)) * Math.pow(horizon, 0.7) * 11
    const star = elevation > 0.45 && noise(x, y, 34) > 0.9982 ? (1 - horizon) * 105 : 0
    return [11 + horizon * 45 + cloud + moonGlow + star, 17 + horizon * 47 + cloud + moonGlow + star, 30 + horizon * 61 + cloud + moonGlow + star, 255]
  })
  const sky = CreateSphere('horizon', { diameter: 455, segments: 32 }, scene)
  const skyMaterial = luminous(scene, 'horizon material', '#000000')
  skyMaterial.emissiveTexture = skyTexture
  skyMaterial.backFaceCulling = false
  skyMaterial.fogEnabled = false
  sky.material = skyMaterial
  sky.isPickable = false
  sky.infiniteDistance = true

  const moonTexture = textureFromPixels(scene, 'moon and haze', 128, 128, (x, y) => {
    const distance = Math.hypot(x - 64, y - 64) / 64
    const crater = noise(Math.floor(x / 4), Math.floor(y / 3), 8) * 30
    const glow = Math.max(0, (1 - distance) ** 3 * 60)
    const disc = distance < 0.29
    return [disc ? 235 - crater : 140, disc ? 217 - crater : 165, disc ? 179 - crater : 230, disc ? 247 : glow]
  })
  moonTexture.hasAlpha = true
  const moonMaterial = luminous(scene, 'moon haze material', '#000000')
  moonMaterial.emissiveTexture = moonTexture
  moonMaterial.opacityTexture = moonTexture
  moonMaterial.fogEnabled = false
  const moon = CreatePlane('moon', { width: 18, height: 18 }, scene)
  moon.position.set(35, 61, 150)
  moon.billboardMode = Mesh.BILLBOARDMODE_ALL
  moon.material = moonMaterial
  moon.isPickable = false

  const hemisphere = new HemisphericLight('sky light', new Vector3(-0.3, 1, -0.4), scene)
  hemisphere.diffuse = color('#c7d0e3')
  hemisphere.groundColor = color('#22252b')
  hemisphere.intensity = 1.05
  const moonlight = new DirectionalLight('moonlight', new Vector3(-0.6, -1, 0.6), scene)
  moonlight.diffuse = color('#8da9d6')
  moonlight.intensity = 0.64
}

function mountainRidges(scene: Scene) {
  const strata = [
    { distance: 152, tint: '#57637b', seed: 1, low: 12, amplitude: 50 },
    { distance: 119, tint: '#363e54', seed: 4, low: 10, amplitude: 43 },
    { distance: 87, tint: '#222a3d', seed: 3, low: 1, amplitude: 28 },
  ]
  for (const { distance, tint, seed, low, amplitude } of strata) {
    const vertices: number[] = []
    const normals: number[] = []
    const indices: number[] = []
    const material = luminous(scene, 'distant cliff material', tint)
    material.backFaceCulling = false
    material.fogEnabled = false
    const segments = 106
    for (let i = 0; i <= segments; i++) {
      const angle = i / segments * TAU
      const radius = distance + (noise(i, 2, seed) - 0.5) * 12
      const ridgeFactor = 0.37 + Math.sin(angle * 5 + seed) * 0.22 + Math.cos(angle * 11 + seed) * 0.16
      const height = low + amplitude * ridgeFactor + (noise(i % segments, 6, seed) - 0.45) * amplitude * 0.41
      const x = Math.sin(angle) * radius
      const z = Math.cos(angle) * radius
      vertices.push(x, -4, z, x, height, z)
      normals.push(0, 0, 1, 0, 0, 1)
      if (i === 0) continue
      const index = i * 2
      indices.push(index - 2, index, index + 1, index - 2, index + 1, index - 1)
    }
    const mesh = new Mesh('distant cliff ridgeline', scene)
    const data = new VertexData()
    data.positions = vertices
    data.normals = normals
    data.indices = indices
    data.applyToMesh(mesh)
    mesh.material = material
    mesh.isPickable = false
    mesh.freezeWorldMatrix()
  }
}

function layPavers(
  scene: Scene, material: StandardMaterial, xMin: number, xMax: number,
  slabWidth: number, slabDepth: number, elevation: number,
) {
  const positions: number[] = []
  const indices: number[] = []
  const normals: number[] = []
  const uvs: number[] = []
  const colors: number[] = []
  const zMin = -23.2
  const zMax = 27.7
  let row = 0
  for (let z = zMin; z < zMax; z += slabDepth, row++) {
    let column = 0
    for (let x = xMin - (row % 2) * slabWidth / 2; x < xMax; x += slabWidth, column++) {
      const seam = 0.043 + noise(column, row, 2) * 0.03
      const left = Math.max(xMin, x) + seam
      const right = Math.min(xMax, x + slabWidth) - seam
      const near = z + seam
      const far = Math.min(zMax, z + slabDepth) - seam
      if (right - left < 0.12 || far - near < 0.12) continue
      const corner = 0.052
      const middle = (left + right) / 2
      const tile = positions.length / 3
      const tint = 0.76 + noise(column, row, 8) * 0.24
      const glow = Math.max(0, 1 - Math.hypot(middle, z - 5.9) / 9) * 0.18
      const chipping = (noise(column, row, 17) - 0.5) * 0.029
      const corners = [[left + corner, near], [right - corner, near + chipping], [right, near + corner], [right, far - corner],
        [right - corner, far], [left + corner, far + chipping], [left, far - corner], [left, near + corner]]
      for (const [index, [px, pz]] of corners.entries()) {
        const bevel = index === 1 || index === 2 ? 0.95 : 1
        positions.push(px, elevation, pz)
        normals.push(0, 1, 0)
        uvs.push(px / 2.7, pz / 2.7)
        colors.push((tint + glow) * bevel, (tint + glow * 0.46) * bevel, tint * bevel, 1)
      }
      for (let i = 1; i < corners.length - 1; i++) indices.push(tile, tile + i, tile + i + 1)
    }
  }
  const pavers = new Mesh('hand-laid courtyard pavers', scene)
  const data = new VertexData()
  data.positions = positions
  data.normals = normals
  data.indices = indices
  data.uvs = uvs
  data.colors = colors
  data.applyToMesh(pavers)
  pavers.material = material
  pavers.isPickable = false
  pavers.freezeWorldMatrix()
}

export function buildCourtyard(scene: Scene, softwareRenderer = false): Courtyard {
  atmosphere(scene)
  mountainRidges(scene)

  const { box, retain, finish } = makeMasonry(scene)
  const wall = surface(scene, 'weathered basalt', '#aab4c0', stoneTexture(scene, 'basalt blocks', [92, 91, 97], 'wall'))
  const inset = surface(scene, 'recessed basalt', '#747885', stoneTexture(scene, 'recess stones', [83, 81, 87], 'wall'))
  const rim = surface(scene, 'carved stone', '#a3abba', stoneTexture(scene, 'carved basalt', [98, 95, 99], 'rough'))
  const edge = surface(scene, 'polished edges', '#a3a7aa', stoneTexture(scene, 'polished basalt', [119, 112, 109], 'rough'))
  const paving = surface(scene, 'courtyard paving', '#a9acba', stoneTexture(scene, 'rough-cut pavers', [88, 93, 101], 'rough'))
  const aisle = surface(scene, 'processional paving', '#c1bab3', stoneTexture(scene, 'aisle slabs', [106, 98, 90], 'rough'))
  const grout = surface(scene, 'dark paver joints', '#252831')
  aisle.maxSimultaneousLights = 3
  const iron = surface(scene, 'blackened iron', '#353840')
  const wood = surface(scene, 'oak', '#a5978b', stoneTexture(scene, 'oak boards', [76, 57, 48], 'wood'))
  const cloth = surface(scene, 'oxblood standards', '#ae5750', stoneTexture(scene, 'woven standards', [107, 53, 51], 'cloth'))
  cloth.backFaceCulling = false
  const gold = surface(scene, 'tarnished bronze', '#9f7648')
  const shadow = luminous(scene, 'deep masonry recess', '#1a1a23')
  const coal = luminous(scene, 'coal bed', '#ac451d')
  const ember = luminous(scene, 'embers', '#ff9447')
  const obstacles: Obstacle[] = []

  const exterior = surface(scene, 'valley rock', '#69707a', stoneTexture(scene, 'valley shale', [56, 57, 66], 'rough'))
  box(exterior, 0, -2.95, 5, 247, 0.7, 247)
  box(inset, 0, -1.34, 5, 62, 2.62, 62)
  const floor = CreateGround('courtyard floor', { width: 60, height: 60 }, scene)
  floor.position.z = 5
  floor.material = grout
  floor.isPickable = false
  layPavers(scene, paving, -29.6, -4.3, 1.24, 0.83, 0.019)
  layPavers(scene, aisle, -3.86, 3.86, 1.56, 0.99, 0.029)
  layPavers(scene, paving, 4.3, 29.6, 1.24, 0.83, 0.019)
  for (const sign of [-1, 1]) {
    box(rim, sign * 4.1, 0.1, 2.5, 0.48, 0.2, 53)
    box(iron, sign * 4.1, 0.205, 2.5, 0.09, 0.02, 53)
  }

  function course(x: number, y: number, z: number, width: number, depth: number) {
    box(rim, x, y, z, width, 0.3, depth)
    box(edge, x, y + 0.18, z, width + 0.1, 0.1, depth + 0.1)
  }

  function merlons(x: number, top: number, z: number, width: number, depth: number) {
    course(x, top - 0.17, z, width + 0.2, depth + 0.2)
    const frontCount = Math.max(2, Math.ceil(width / 2))
    const sideCount = Math.max(2, Math.ceil(depth / 2))
    for (const sign of [-1, 1]) {
      for (let i = 0; i < frontCount; i++) {
        const offset = (i / (frontCount - 1) - 0.5) * (width - 0.9)
        box(wall, x + offset, top + 0.62, z + sign * (depth / 2 - 0.4), 0.96, 1.25, 0.8)
        box(edge, x + offset, top + 1.27, z + sign * (depth / 2 - 0.4), 1.07, 0.15, 0.95)
      }
      for (let i = 1; i < sideCount - 1; i++) {
        const offset = (i / (sideCount - 1) - 0.5) * (depth - 0.8)
        box(wall, x + sign * (width / 2 - 0.42), top + 0.62, z + offset, 0.8, 1.25, 0.96)
      }
    }
  }

  function tower(x: number, z: number, width: number, depth: number, height: number) {
    box(wall, x, height / 2, z, width, height, depth)
    box(inset, x, 0.36, z, width + 1.03, 0.72, depth + 0.88)
    course(x, 0.89, z, width + 0.77, depth + 0.72)
    course(x, height - 1.4, z, width + 0.48, depth + 0.38)
    course(x, height * 0.53, z, width + 0.14, depth + 0.14)
    merlons(x, height, z, width + 0.18, depth + 0.18)
    for (const sign of [-1, 1]) {
      box(rim, x + sign * (width / 2 - 0.24), height / 2, z - depth / 2 - 0.02, 0.52, height, 0.36)
    }
    obstacles.push({ x, z, halfWidth: width / 2 + 0.55, halfDepth: depth / 2 + 0.5 })
  }

  function arch(
    x: number, base: number, z: number, width: number, height: number,
    filling: StandardMaterial, trim: number, yaw = 0, bars = false,
  ) {
    const localPoint = (u: number, y: number, depth = 0) => [x + Math.cos(yaw) * u + Math.sin(yaw) * depth, y, z - Math.sin(yaw) * u + Math.cos(yaw) * depth] as const
    const half = width / 2
    const spring = height * 0.58
    const crown = height - spring
    const archPoint = (t: number, sign: number) => [sign * half * (1 - t * t), spring + crown * t] as const
    const opening = [[-half, 0], [half, 0], [half, spring]]
    const segments = 9
    for (const sign of [1, -1]) {
      for (let segment = 1; segment <= segments; segment++) {
        const t = sign > 0 ? segment / segments : 1 - segment / segments
        const point = archPoint(t, sign)
        opening.push([point[0], point[1]])
      }
    }
    const silhouette = new Mesh('pointed arch recess', scene)
    const data = new VertexData()
    data.positions = opening.flatMap(([u, y]) => [...localPoint(u, base + y, -0.022)])
    data.uvs = opening.flatMap(([u, y]) => [(u + half) / 2.7, y / 2.7])
    data.indices = []
    for (let i = 1; i < opening.length - 1; i++) data.indices.push(0, i, i + 1)
    const normals: number[] = []
    VertexData.ComputeNormals(data.positions, data.indices, normals)
    data.normals = normals
    data.applyToMesh(silhouette)
    retain(silhouette, filling)
    for (const sign of [-1, 1]) {
      const pillar = localPoint(sign * (half + trim * 0.37), base + spring / 2, -0.08)
      box(rim, ...pillar, trim, spring, trim * 1.25, yaw)
      const baseStone = localPoint(sign * (half + trim * 0.37), base + trim * 0.35, -0.14)
      box(edge, ...baseStone, trim * 1.54, trim * 0.61, trim * 1.33, yaw)
      for (let i = 0; i < segments; i++) {
        const [u1, y1] = archPoint(i / segments, sign)
        const [u2, y2] = archPoint((i + 1) / segments, sign)
        const length = Math.hypot(u2 - u1, y2 - y1)
        const center = localPoint((u1 + u2) / 2 + sign * trim * 0.23, base + (y1 + y2) / 2 + trim * 0.18, -0.1)
        box(i % 3 === 0 ? edge : rim, ...center, length + 0.07, trim, trim * 1.08, yaw, Math.atan2(y2 - y1, u2 - u1))
      }
    }
    const keystone = localPoint(0, base + height + trim * 0.08, -0.13)
    box(edge, ...keystone, trim * 0.8, trim * 1.18, trim * 1.22, yaw)
    if (!bars) return
    for (const lane of [-0.62, 0, 0.62]) {
      const length = spring + crown * Math.sqrt(1 - Math.abs(lane)) - trim * 0.35
      const position = localPoint(lane * half, base + length / 2, -0.06)
      box(iron, ...position, 0.055, length, 0.07, yaw)
    }
    const bar = localPoint(0, base + spring * 0.58, -0.105)
    box(iron, ...bar, width, 0.065, 0.085, yaw)
  }

  function standard(x: number, z: number, top: number, length: number, yaw = 0) {
    box(iron, x, top + 0.02, z, 1.97, 0.075, 0.1, yaw)
    const standardMesh = new Mesh('oxblood academy pennant', scene)
    const data = new VertexData()
    const points = [[-0.72, 0], [0.72, 0], [0.68, -length * 0.88], [0, -length], [-0.68, -length * 0.88]]
    data.positions = points.flatMap(([u, v]) => [x + u * Math.cos(yaw), top + v, z - u * Math.sin(yaw)])
    data.indices = [0, 1, 2, 0, 2, 3, 0, 3, 4]
    data.uvs = points.flatMap(([u, v]) => [(u + 0.72) / 1.44, 1 + v / length])
    const normals: number[] = []
    VertexData.ComputeNormals(data.positions, data.indices, normals)
    data.normals = normals
    data.applyToMesh(standardMesh)
    retain(standardMesh, cloth)
    const badgeX = x - Math.sin(yaw) * 0.012
    const badgeZ = z - Math.cos(yaw) * 0.012
    box(gold, badgeX, top - length * 0.38, badgeZ, 0.38, 0.38, 0.02, yaw, Math.PI / 4)
    box(cloth, badgeX - Math.sin(yaw) * 0.012, top - length * 0.38, badgeZ - Math.cos(yaw) * 0.012, 0.24, 0.24, 0.02, yaw, Math.PI / 4)
    box(gold, badgeX, top - length * 0.65, badgeZ, 0.44, 0.04, 0.02, yaw)
  }

  box(wall, 0, 7.2, 30.5, 28, 14.4, 7.6)
  box(inset, 0, 0.62, 30.3, 29.1, 1.24, 8.2)
  course(0, 9.0, 30.0, 28.4, 8.02)
  course(0, 13.22, 30.0, 28.9, 8.18)
  merlons(0, 14.4, 30.0, 28, 7.7)
  tower(0, 32.8, 9.2, 8.9, 24.2)
  tower(-16.2, 28.5, 7.1, 8.1, 19.5)
  tower(16.2, 28.5, 7.1, 8.1, 19.5)
  obstacles.push({ x: 0, z: 30.5, halfWidth: 14.6, halfDepth: 4.5 })
  arch(0, 0.12, 26.56, 5.72, 8.7, wood, 0.59)
  for (const x of [-0.79, 0.79]) {
    box(iron, x, 2.46, 26.44, 0.085, 0.84, 0.11)
    box(iron, x, 2.52, 26.37, 0.28, 0.09, 0.11)
  }
  for (const y of [1.47, 3.39, 5.25]) box(iron, 0, y, 26.43, 5.75, 0.13, 0.143)
  for (const x of [-10.9, -7.1, 7.1, 10.9]) arch(x, 9.35, 26.63, 1.27, 3.25, shadow, 0.24, 0, true)
  for (const x of [-12.9, -8.5, 8.5, 12.9]) {
    box(rim, x, 4.43, 26.32, 0.67, 8.85, 0.83)
    box(edge, x, 0.42, 26.16, 0.94, 0.84, 0.99)
  }
  for (const x of [-16.2, 16.2]) {
    arch(x, 10, 24.43, 0.9, 3.4, shadow, 0.21, 0, true)
    arch(x, 15, 24.43, 1.04, 3.3, shadow, 0.23, 0, true)
    standard(x, 24.1, 9.14, 4.55)
  }
  arch(0, 18.5, 28.32, 1.5, 4.55, shadow, 0.32, 0, true)
  standard(-4.9, 26.36, 6.92, 3.92)
  standard(4.9, 26.36, 6.92, 3.92)

  for (const sign of [-1, 1]) {
    box(wall, sign * 28.7, 4, 1.3, 2.6, 8.0, 44.8)
    course(sign * 28.7, 8.0, 1.3, 2.92, 45)
    box(inset, sign * 27.48, 0.26, 1.3, 0.62, 0.52, 45)
    obstacles.push({ x: sign * 28.7, z: 1.3, halfWidth: 1.47, halfDepth: 22.4 })
    tower(sign * 24.8, 20.4, 5.3, 6.1, 14.05)
    tower(sign * 26.6, -17.6, 6.1, 6.4, 12.4)
    arch(sign * 24.8, 8.65, 17.32, 0.95, 3.48, shadow, 0.25, 0, true)
    for (const z of [-8.9, -2.05, 4.8, 11.65]) {
      arch(sign * 27.36, 0.57, z, 3.6, 5.7, shadow, 0.37, sign * Math.PI / 2, true)
    }
    for (const z of [-12.45, -5.6, 1.25, 8.1, 14.95]) {
      box(rim, sign * 27.02, 3.97, z, 1.48, 7.96, 0.66)
      box(edge, sign * 26.95, 0.46, z, 1.93, 0.92, 0.95)
      box(edge, sign * 26.97, 7.56, z, 1.76, 0.34, 0.84)
    }
    standard(sign * 26.55, 1.28, 6.88, 4.3, sign * Math.PI / 2)
    for (let z = -14; z < 17; z += 2.06) {
      box(wall, sign * 27.55, 8.66, z, 0.85, 1.36, 0.93)
      box(edge, sign * 27.55, 9.39, z, 1.0, 0.15, 1.09)
    }
    box(wall, sign * 16.1, 2.85, -23, 21.3, 5.7, 2.3)
    course(sign * 16.1, 5.68, -23, 21.6, 2.48)
    box(wood, sign * 14.1, 0.63, 15.5, 2.0, 1.26, 1.38)
    box(wood, sign * 15.5, 0.44, 17.2, 1.47, 0.87, 1.23)
    box(iron, sign * 14.85, 0.63, 15.5, 0.11, 1.31, 1.41)
    box(iron, sign * 13.35, 0.63, 15.5, 0.11, 1.31, 1.41)
    obstacles.push({ x: sign * 14.1, z: 15.5, halfWidth: 1.0, halfDepth: 0.69 })
    obstacles.push({ x: sign * 15.5, z: 17.2, halfWidth: 0.74, halfDepth: 0.62 })
  }
  arch(0, 0.0, -24.06, 5.8, 5.95, wood, 0.52, Math.PI)

  const radial = (name: string, material: StandardMaterial, x: number, y: number, z: number, diameter: number, height: number, top = diameter) => {
    const mesh = retain(CreateCylinder(name, { diameterBottom: diameter, diameterTop: top, height, tessellation: 12 }, scene), material)
    mesh.position.set(x, y, z)
  }

  for (const [x, z, radius] of [[0, 5.9, 2.5], [11, 18, 3.8]]) {
    radial('dais bottom', rim, x, 0.10, z, radius * 2, 0.20)
    radial('dais rim', edge, x, 0.24, z, radius * 1.9, 0.095)
    radial('dais centre', inset, x, 0.29, z, radius * 1.73, 0.06)
    for (let i = 0; i < 12; i++) {
      const angle = i / 12 * TAU
      box(gold, x + Math.sin(angle) * radius * 0.74, 0.328, z + Math.cos(angle) * radius * 0.74, 0.21, 0.022, 0.045, angle)
    }
  }
  for (let i = 0; i < 16; i++) {
    const angle = i / 16 * TAU
    const diameter = 0.21 + noise(i, 1, 8) * 0.19
    radial('glowing coal', i % 4 === 0 ? ember : coal, Math.sin(angle) * 0.48, 1.45 + noise(i, 4, 8) * 0.15, 5.9 + Math.cos(angle) * 0.38, diameter, 0.085, diameter * 0.73)
  }
  radial('brazier column', rim, 0, 0.65, 5.9, 0.88, 0.7, 0.72)
  radial('iron brazier', iron, 0, 1.15, 5.9, 0.85, 0.61, 1.58)
  radial('brazier lip', gold, 0, 1.44, 5.9, 1.63, 0.12, 1.63)
  obstacles.push({ x: 0, z: 5.9, halfWidth: 1.07, halfDepth: 1.07 })

  const particleTexture = textureFromPixels(scene, 'fire particles', 32, 32, (x, y) => {
    const distance = Math.hypot((x - 15.5) / 15.5, (y - 15.5) / 15.5)
    return [255, 239, 201, Math.max(0, 1 - distance) ** 1.8 * 255]
  })
  particleTexture.hasAlpha = true

  function fire(name: string, x: number, y: number, z: number, size: number, lighting = false) {
    const particles = new ParticleSystem(name, size > 0.8 ? 42 : 24, scene)
    particles.particleTexture = particleTexture
    particles.emitter = new Vector3(x, y, z)
    particles.minEmitBox.set(-size * 0.25, 0, -size * 0.23)
    particles.maxEmitBox.set(size * 0.25, size * 0.12, size * 0.23)
    particles.direction1.set(-0.15, 0.75, -0.17)
    particles.direction2.set(0.19, 1.12, 0.13)
    particles.minSize = size * 0.19
    particles.maxSize = size * 0.65
    particles.minLifeTime = 0.36
    particles.maxLifeTime = 1.06
    particles.minEmitPower = size * 0.45
    particles.maxEmitPower = size * 1.45
    particles.emitRate = size > 0.8 ? 38 : 26
    particles.color1 = new Color4(1, 0.3, 0.062, 0.68)
    particles.color2 = new Color4(1, 0.66, 0.23, 0.8)
    particles.colorDead = new Color4(0.53, 0.16, 0.066, 0)
    particles.blendMode = ParticleSystem.BLENDMODE_ADD
    particles.start()
    if (lighting) {
      const flame = new PointLight(`${name} illumination`, new Vector3(x, y + 0.29, z), scene)
      flame.diffuse = color('#ff963e')
      flame.specular = color('#fa8e46')
      flame.range = size > 0.8 ? 14 : 9
      flame.intensity = size > 0.8 ? 0.82 : 0.62
      flame.falloffType = PointLight.FALLOFF_STANDARD
    }
  }

  fire('central brazier fire', 0, 1.52, 5.9, 1.16, true)
  const torchPosts = [[-4.75, -9.8], [4.75, -9.8], [-7.2, 22.8], [7.2, 22.8], [-22.05, -5.1], [22.05, -5.1], [-21.1, 13.9], [21.1, 13.9]]
  for (let i = 0; i < torchPosts.length; i++) {
    const [x, z] = torchPosts[i]
    radial('torch base', rim, x, 0.18, z, 0.89, 0.36, 0.72)
    radial('forged torch column', iron, x, 1.28, z, 0.24, 2.23, 0.2)
    radial('torch crown', iron, x, 2.46, z, 0.26, 0.45, 0.58)
    radial('torch bowl', gold, x, 2.69, z, 0.56, 0.095)
    radial('torch coals', ember, x, 2.75, z, 0.42, 0.1)
    fire('torch flame', x, 2.79, z, 0.48, i < 2 && !softwareRenderer)
    obstacles.push({ x, z, halfWidth: 0.44, halfDepth: 0.44 })
  }
  finish()

  return {
    obstacles,
    bounds: { minX: -27.9, maxX: 27.9, minZ: -21.5, maxZ: 32 },
    spawn: { x: 0, z: -16.8 },
    dragonPerch: { x: 11, z: 18 },
  }
}
