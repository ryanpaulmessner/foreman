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

test('a finish notification posts once across reloads and its click opens the session page', async () => {
  const saved = new Map([['foreman:finish-notifications:v1', JSON.stringify({seen: {}})]])
  const sent = []
  const opened = []
  Object.defineProperty(globalThis, 'navigator', {value: {locks: {request: async (_, fn) => fn()}}, configurable: true})
  globalThis.localStorage = {getItem: key => saved.get(key), setItem: (key, value) => saved.set(key, value)}
  globalThis.window = {focus: () => {}, location: {assign: url => opened.push(url)}}
  globalThis.Notification = class {
    static permission = 'granted'
    constructor(title, options) { this.closed = false; sent.push({title, options, notification: this}) }
    close() { this.closed = true }
  }
  const {deliverFinishes} = await import(`data:text/javascript;base64,${Buffer.from(source + '\n// finish').toString('base64')}`)
  const finish = {id: 'session:s-1:finish:1', title: 'coordinator finished', body: 'foreman · main coordinator', url: '/sessions/s-1'}
  await deliverFinishes([finish])
  await deliverFinishes([finish])
  const reloaded = await import(`data:text/javascript;base64,${Buffer.from(source + '\n// finish reload').toString('base64')}`)
  await reloaded.deliverFinishes([finish])
  assert.equal(sent.length, 1)
  assert.equal(sent[0].title, 'coordinator finished')
  assert.equal(sent[0].options.body, 'foreman · main coordinator')
  sent[0].notification.onclick()
  assert.deepEqual(opened, ['/sessions/s-1'])
  assert.equal(sent[0].notification.closed, true)
  // The card ledger is separate: the finish path leaves it untouched.
  assert.equal(saved.has('foreman:notifications:v1'), false)
})

test('the first visit sets a finish baseline without a notification', async () => {
  const saved = new Map()
  const sent = []
  Object.defineProperty(globalThis, 'navigator', {value: {locks: {request: async (_, fn) => fn()}}, configurable: true})
  globalThis.localStorage = {getItem: key => saved.get(key), setItem: (key, value) => saved.set(key, value)}
  globalThis.Notification = class {
    static permission = 'granted'
    constructor(title) { sent.push(title) }
  }
  const {deliverFinishes} = await import(`data:text/javascript;base64,${Buffer.from(source + '\n// baseline').toString('base64')}`)
  await deliverFinishes([{id: 'session:s-1:finish:1', title: 'old finished', body: '', url: '/sessions/s-1'}])
  assert.deepEqual(sent, [])
  await deliverFinishes([{id: 'session:s-1:finish:2', title: 'new finished', body: '', url: '/sessions/s-1'}])
  assert.deepEqual(sent, ['new finished'])
})
