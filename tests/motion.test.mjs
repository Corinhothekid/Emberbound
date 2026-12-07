import assert from 'node:assert/strict'
import { test } from 'node:test'
import { advanceFlight, canOccupy, movementDirection, slideOnGround, turnToward } from '../src/game/motion.ts'

const bounds = { minX: -5, maxX: 5, minZ: -5, maxZ: 5 }
const barriers = [{ x: 0, z: 0, halfWidth: 1, halfDepth: 1 }]
const flightArea = { bounds, obstacles: barriers, footprint: 0.75, range: 30, ceiling: 24, wallClearance: 8 }

test('movement follows camera yaw and normalizes diagonals', () => {
  const forward = movementDirection(1, 0, Math.PI / 2)
  assert.ok(Math.abs(forward.x - 1) < 1e-9)
  assert.ok(Math.abs(forward.z) < 1e-9)
  const diagonal = movementDirection(1, 1, 0)
  assert.ok(Math.abs(Math.hypot(diagonal.x, diagonal.z) - 1) < 1e-9)
})

test('courtyard bounds and obstacles account for the rider radius', () => {
  assert.equal(canOccupy({ x: 4.7, z: 0 }, 0.4, bounds, barriers), false)
  assert.equal(canOccupy({ x: 1.2, z: 1.2 }, 0.4, bounds, barriers), false)
  assert.equal(canOccupy({ x: 1.4, z: 1.4 }, 0.4, bounds, barriers), true)
  assert.deepEqual(slideOnGround({ x: -1.5, z: 0 }, 0.5, 0.6, 0.4, bounds, barriers), { x: -1.5, z: 0.6 })
})

test('turning follows the shorter path across the yaw seam', () => {
  const initial = Math.PI - 0.1
  const updated = turnToward(initial, -Math.PI + 0.1, 10, 0.1)
  assert.ok(updated > initial)
  assert.ok(updated < Math.PI + 0.1)
})

test('flight can climb and land above clear courtyard ground', () => {
  const airborne = advanceFlight({ x: 0, y: 0, z: -3 }, { x: 1, y: 4, z: 0 }, flightArea)
  assert.deepEqual(airborne, { x: 1, y: 4, z: -3, canLandHere: true })
  const landed = advanceFlight(airborne, { x: 0, y: -5, z: 0 }, flightArea)
  assert.deepEqual(landed, { x: 1, y: 0, z: -3, canLandHere: true })
})

test('low flight rejects obstacles and can still land in its previous clear position', () => {
  const landing = advanceFlight({ x: 0, y: 3, z: -3 }, { x: 0, y: -3, z: 2 }, flightArea)
  assert.deepEqual(landing, { x: 0, y: 0, z: -3, canLandHere: true })
})

test('flight enforces level limits and holds clearance outside the landing area', () => {
  const edge = advanceFlight({ x: 0, y: 10, z: -3 }, { x: 0, y: 40, z: -80 }, flightArea)
  assert.deepEqual(edge, { x: 0, y: 24, z: -30, canLandHere: false })
  const hover = advanceFlight(edge, { x: 0, y: -30, z: 0 }, flightArea)
  assert.deepEqual(hover, { x: 0, y: 8, z: -30, canLandHere: false })
})
