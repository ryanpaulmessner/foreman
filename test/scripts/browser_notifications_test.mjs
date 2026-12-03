import test from 'node:test'
import assert from 'node:assert/strict'
import {readFile} from 'node:fs/promises'

const source = await readFile(new URL('../../assets/js/browser_notifications.js', import.meta.url), 'utf8')
const {deliver} = await import(`data:text/javascript;base64,${Buffer.from(source).toString('base64')}`)

test('wake notifications post once per durable identity across reloads', async () => {
  const saved = new Map([['foreman:notifications:v1', JSON.stringify({seen: {}})]])
  const sent = []
  Object.defineProperty(globalThis, 'navigator', {value: {locks: {request: async (_, fn) => fn()}}, configurable: true})
  globalThis.localStorage = {getItem: key => saved.get(key), setItem: (key, value) => saved.set(key, value)}
  globalThis.Notification = class {
    static permission = 'granted'
    constructor(title) { sent.push(title) }
  }
  const wake = {id: 'card:snooze:1', kind: 'decision', ticket: 's-1', title: 'Back from snooze: Ship?'}
  await deliver([wake])
  await deliver([wake])
  const reloaded = await import(`data:text/javascript;base64,${Buffer.from(source + '\n// reload').toString('base64')}`)
  await reloaded.deliver([wake])
  assert.deepEqual(sent, ['Back from snooze: Ship?'])
  await deliver([{...wake, id: 'card:snooze:2'}])
  assert.equal(sent.length, 2)
})
