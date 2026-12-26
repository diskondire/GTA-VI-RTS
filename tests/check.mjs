// Offline only. Supply luau-web 1.5.1 via Node resolution or its entry path as argv[2].
import { readFileSync } from 'node:fs'
import { pathToFileURL } from 'node:url'
const { LuauState } = await import(process.argv[2] ? pathToFileURL(process.argv[2]).href : 'luau-web')
const read = file => readFileSync(new URL(file, import.meta.url), 'utf8')
const script = read('../scripts/rts_mouse.luau')
const vm = await LuauState.createAsync()
try {
  vm.loadstring(script, 'rts_mouse', true)
  const harness = read('mock.luau').replace('-- SCRIPT UNDER TEST', () => script)
  await vm.loadstring(harness, 'mouse_checks', true)()
} finally {
  vm.destroy()
}
