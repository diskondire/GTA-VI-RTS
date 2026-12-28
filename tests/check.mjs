// Offline only. Supply luau-web 1.5.1 via Node resolution or its entry path as argv[2].
import { readFileSync } from 'node:fs'
import { pathToFileURL } from 'node:url'
const { LuauState } = await import(process.argv[2] ? pathToFileURL(process.argv[2]).href : 'luau-web')
const read = file => readFileSync(new URL(file, import.meta.url), 'utf8')
const script = read('../scripts/rts_mouse.luau')
const modules = ['rts_orders', 'rts_terrain', 'rts_factions', 'rts_infantry', 'rts_tactics', 'rts_loadout', 'rts_entry', 'rts_symbols', 'rts_carbon', 'rts_markers', 'rts_transport', 'rts_scout', 'rts_telemetry', 'rts_roster', 'rts_response', 'rts_posts', 'rts_area', 'rts_battle', 'rts_groups', 'rts_map', 'rts_preview', 'rts_templates', 'rts_catalogue', 'rts_editor', 'rts_hud', 'rts_airport_trial']
const vm = await LuauState.createAsync()
try {
  vm.loadstring(script, 'rts_mouse', true)
  const trial = read('airport_trial.luau').replace('-- RESEARCH TRIAL', () => read('../scripts/lib/rts_airport_trial.luau'))
  await vm.loadstring(trial, 'airport_trial', true)()
  const experiments = ['area_objective', 'scenario_file', 'scenario']
  const loaders = [...modules, ...experiments].map(name => {
    const path = experiments.includes(name) ? '../experiments/' : '../scripts/lib/'
    const source = read(path + name + '.luau')
    vm.loadstring(source, name, true)
    return `modules.${name} = (function()\n${source}\nend)()`
  })
  const harness = read('mock.luau')
    .replace('-- LIBRARIES', () => loaders.join('\n'))
    .replace('-- UNIT MOCK', () => read('actors.luau') + '\n' + read('mock_transport.luau'))
    .replace('-- UNIT TESTS', () => read('roster.luau'))
    .replace('-- BATTLE TESTS', () =>
      ['battle', 'transport', 'groups', 'orders', 'telemetry', 'firefights', 'tactics', 'area_objective', 'scenario', 'area_orders', 'area_posts']
        .map(name => (['firefights', 'tactics', 'area_objective', 'scenario', 'area_orders', 'area_posts'].includes(name) ? read('combat_field.luau') + '\n' : '') + read(name + '.luau')).join('\nend\ndo\n'))
    .replace('-- TERRAIN MOCK', () => read('world.luau'))
    .replace('-- SCRIPT UNDER TEST', () => script)
    .replace('-- EDITOR TESTS', () => read('loadout.luau') + '\n' + read('response.luau') + '\n' + read('preview.luau') + '\n' + read('catalogue.luau') + '\n' + read('templates.luau') + '\n' + read('carbon.luau') + '\n' + read('editor.luau'))
    .replace('-- TERRAIN TESTS', () => read('terrain.luau'))
  try {
    await vm.loadstring(harness, 'mouse_checks', true)()
  } catch (error) {
    const line = Number(error.message.match(/"mouse_checks"\]:(\d+):/)?.[1])
    if (line) console.error(harness.split('\n').slice(line-2,line+1).join('\n'))
    throw error
  }
} finally {
  vm.destroy()
}
