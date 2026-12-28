// Optional offline cross-check with a local, trusted VISE 1.0.0 SDK scripts/lib directory.
import { readFileSync } from 'node:fs'
import { join } from 'node:path'
import { pathToFileURL } from 'node:url'

const [, , lib, modulePath] = process.argv
if (!lib) throw Error('Usage: node tests/check_vehicle_data.mjs <SDK scripts/lib> [luau-web entry]')
const { LuauState } = await import(modulePath ? pathToFileURL(modulePath).href : 'luau-web')
const helpers = readFileSync(join(lib, 'vise_helpers.luau'), 'utf8')
const vehicles = readFileSync(join(lib, 'vehicle_helpers.luau'), 'utf8')
const catalogue = readFileSync(new URL('../experiments/ground_catalogue.luau', import.meta.url), 'utf8')
const specs = [...vehicles.matchAll(/\bspec\s*=\s*"([a-z0-9_]+:0x[A-Fa-f0-9]{8})"/g)].map(m => m[1])
if (!specs.length) throw Error('Missing SDK vehicle specs')
const vm = await LuauState.createAsync()
try {
  const source = `
local sdk=(function()
${helpers}
end)()
for name,hash in sdk.KNOWN_MODEL_HASHES do assert(sdk.model_hash64(name)==hash,name) end
local function require(name)
    assert(name=="rts_transport")
    return {model=sdk.model_hash64("shuttle")}
end
local Ground=(function()
${catalogue}
end)()
local specs={${specs.map(s => JSON.stringify(s)).join(',')}}
local all=Ground.rows("All factions")
local verified,external=0,0
for _,row in all do
    assert(sdk.model_hash64(row.key)==row.model,row.key)
    if row.preset then
        local spec=string.format("%s:0x%08X",row.key,row.preset)
        if table.find(specs,spec) then verified+=1
        else
            assert(spec=="granger:0xF6263CCA",spec)
            external+=1
        end
    end
end
assert(#all==15 and verified==4 and external==1)
print("PASS 15 vehicle model hashes, 4 SDK presets. Granger preset requires independent menu verification.")
`
  await vm.loadstring(source, 'vehicle_data', true)()
} finally {
  vm.destroy()
}
