-- VOCACOES: tudo o que muda entre Knight, Paladin, Druid e Sorcerer.
-- Level, mana, recarga e grupo vem do cliente do Primot (game_helper/helper_config.lua, gerado do spells.xml).
-- p = forca estimada por monstro acertado. E so o ponto de partida: ataque.lua mede o dano real e corrige.
-- gcd = 0: a magia nao trava o grupo, entao soma com as outras na mesma rodada.
-- forma: nil = alvo unico; circulo r; frente (3 sqm); onda (largura de cada fileira); raio (comprimento)
local function m(lvl, mana, g, r, p, forma, extra)
  local s = { lvl = lvl, mana = mana, g = g, cd = 2000, r = r, p = p, forma = forma }
  for k, v in pairs(extra or {}) do s[k] = v end
  return s
end
local function circulo(r) return { t = "circulo", r = r } end
local function onda(...) return { t = "onda", l = { ... } } end
local function raio(n) return { t = "raio", n = n } end
local FRENTE = { t = "frente" }
local SOMA = { gcd = 0 }

SPELLS = {
  -- cura (grupo 2)
  ["exura"]               = { lvl = 9,   mana = 20,  g = 2, cd = 1000 },
  ["exura gran"]          = { lvl = 20,  mana = 70,  g = 2, cd = 1000 },
  ["exura vita"]          = { lvl = 30,  mana = 160, g = 2, cd = 1000 },
  ["exura san"]           = { lvl = 35,  mana = 160, g = 2, cd = 1000 },
  ["exura gran san"]      = { lvl = 60,  mana = 210, g = 2, cd = 1000 },
  ["exura ico"]           = { lvl = 10,  mana = 40,  g = 2, cd = 1000 },
  ["exura gran ico"]      = { lvl = 80,  mana = 200, g = 2, cd = 1000 },
  ["exura sio"]           = { lvl = 18,  mana = 140, g = 2, cd = 1000 },
  ["exura gran sio"]      = { lvl = 300, mana = 400, g = 2, cd = 60000, gcd = 1000 },
  ["exura gran mas res"]  = { lvl = 36,  mana = 150, g = 2, cd = 2000, gcd = 1000 },
  -- tirar condicao: 6 s de recarga cada uma, trava a cura por 1 s
  ["exana pox"]           = { lvl = 10,  mana = 30,  g = 2, cd = 6000, gcd = 1000 },
  ["exana flam"]          = { lvl = 30,  mana = 30,  g = 2, cd = 6000, gcd = 1000 },
  ["exana vis"]           = { lvl = 22,  mana = 30,  g = 2, cd = 6000, gcd = 1000 },
  ["exana kor"]           = { lvl = 30,  mana = 30,  g = 2, cd = 6000, gcd = 1000 },
  ["exana mort"]          = { lvl = 80,  mana = 40,  g = 2, cd = 6000, gcd = 1000 },
  ["utura"]               = { lvl = 50,  mana = 75,  g = 2, cd = 60000, gcd = 1000 },
  ["utura gran"]          = { lvl = 100, mana = 165, g = 2, cd = 60000, gcd = 1000 },
  -- suporte (grupo 3). O utito do paladin divide o grupo com a cura
  ["utani hur"]           = { lvl = 14,  mana = 60,  g = 3, cd = 1000 },
  ["utani tempo hur"]     = { lvl = 25,  mana = 100, g = 3, cd = 2000 },
  ["utamo tempo san"]     = { lvl = 55,  mana = 400, g = 3, cd = 2000 },
  ["utani gran hur"]      = { lvl = 20,  mana = 100, g = 3, cd = 1000 },
  ["utamo vita"]          = { lvl = 14,  mana = 50,  g = 3, cd = 5000, gcd = 1000 },
  ["utito tempo"]         = { lvl = 60,  mana = 290, g = 3, cd = 10000, gcd = 2000 },
  ["utito tempo san"]     = { lvl = 60,  mana = 450, g = 2, cd = 10000, gcd = 2000 },

  -- KNIGHT
  ["exori ico"]           = m(16, 30, 1, 1, 0.9),
  ["exori hur"]           = m(28, 40, 1, 5, 0.6),
  ["exori mas"]           = m(33, 160, 1, 3, 0.35, circulo(3)),
  ["exori"]               = m(35, 115, 1, 1, 0.5, circulo(1)),
  ["exori min"]           = m(70, 200, 1, 1, 0.75, FRENTE),
  ["exori gran"]          = m(90, 340, 1, 1, 1.0, circulo(1)),
  ["exori max"]           = m(750, 340, 1, 1, 1.5, circulo(1)),
  ["exori gran ico"]      = m(110, 300, 4, 1, 2.0),
  ["exori prime"]         = m(300, 600, 4, 1, 1.2, circulo(1)),
  ["exori max ico"]       = m(750, 300, 4, 1, 3.0),

  -- PALADIN
  ["exori con"]           = m(23, 25, 1, 7, 0.6),
  ["exori san"]           = m(40, 20, 1, 4, 0.55),
  ["exori gran con"]      = m(90, 55, 1, 7, 0.95),
  ["exevo prime san"]     = m(300, 460, 1, 3, 1.0, circulo(3)),
  ["exori max san"]       = m(750, 20, 1, 4, 1.3),
  ["exori max con"]       = m(1000, 55, 1, 7, 1.8),
  ["exevo mas san"]       = m(50, 160, 4, 3, 0.8, circulo(3)),
  ["exevo max san"]       = m(500, 500, 4, 3, 1.4, circulo(3)),

  -- MAGOS (os dois)
  ["exori vis"]           = m(12, 20, 1, 3, 0.6),
  ["exori tera"]          = m(13, 20, 1, 3, 0.6),
  ["exori flam"]          = m(14, 20, 1, 3, 0.6),
  ["exori frigo"]         = m(15, 20, 1, 3, 0.6),
  ["exori gran vis"]      = m(80, 60, 1, 3, 0.95),
  ["exevo gran mas mort"] = m(300, 2500, 1, 5, 1.3, circulo(5), SOMA),
  ["exevo max flam"]      = m(500, 7000, 1, 5, 2.2, circulo(5), SOMA),
  ["exevo max vis lux"]   = m(750, 3000, 1, 7, 2.0, raio(7)),
  ["exori zetra"]         = m(1000, 10000, 1, 4, 6.0),

  -- DRUID
  ["exori moe ico"]       = m(16, 20, 1, 3, 0.6),
  ["exevo frigo hur"]     = m(18, 25, 1, 4, 0.5, onda(1, 3, 3, 3)),
  ["exevo tera hur"]      = m(38, 210, 1, 5, 0.75, onda(1, 3, 3, 3, 5)),
  ["exevo gran frigo hur"]= m(40, 170, 1, 3, 0.95, onda(1, 3, 3)),
  ["exori gran tera"]     = m(70, 60, 1, 3, 0.95),
  ["exori gran frigo"]    = m(80, 60, 1, 3, 0.95),
  ["exevo prime pox"]     = m(300, 3000, 1, 5, 1.5, circulo(5), SOMA),
  ["exori max tera"]      = m(90, 100, 4, 3, 1.6),
  ["exori max frigo"]     = m(100, 100, 4, 3, 1.6),
  ["exevo gran mas tera"] = m(55, 700, 4, 5, 1.0, circulo(5)),
  ["exevo gran mas frigo"]= m(60, 1050, 4, 5, 1.1, circulo(5)),

  -- SORCERER
  ["exori mort"]          = m(16, 20, 1, 3, 0.6),
  ["exevo flam hur"]      = m(18, 25, 1, 4, 0.5, onda(1, 3, 3, 3)),
  ["exevo vis lux"]       = m(23, 40, 1, 5, 0.55, raio(5)),
  ["exevo gran vis lux"]  = m(29, 110, 1, 7, 1.0, raio(7)),
  ["exevo vis hur"]       = m(38, 170, 1, 5, 0.9, onda(1, 3, 3, 3, 5)),
  ["exori amp vis"]       = m(55, 60, 1, 4, 0.8),
  ["exori gran flam"]     = m(70, 60, 1, 3, 0.95),
  ["exevo prime flam"]    = m(300, 4200, 1, 5, 1.8, circulo(5), { gcd = 0, cd = 4000 }),
  ["exori max flam"]      = m(100, 100, 4, 3, 1.6),
  ["exori max vis"]       = m(100, 100, 4, 3, 1.6),
  ["exevo gran mas vis"]  = m(55, 600, 4, 5, 1.0, circulo(5)),
  ["exevo gran mas flam"] = m(60, 1100, 4, 5, 1.1, circulo(5), SOMA),
}

-- runas: entram na mesma disputa das magias, pelo dano. O dano depende do magic level, entao cada vocacao tem o seu peso
RUNAS = {
  { nome = "Mega SD", id = 3150, lvl = 45, p = 2.2, cd = 2000 },
  { nome = "SD", id = 3155, lvl = 45, p = 1.7, cd = 1000 },
  { nome = "Avalanche", id = 3161, lvl = 30, p = 0.65, cd = 2000, area = true },
  { nome = "GFB", id = 3191, lvl = 30, p = 0.65, cd = 2000, area = true },
  { nome = "Thunderstorm", id = 3202, lvl = 28, p = 0.65, cd = 2000, area = true },
  { nome = "Stone Shower", id = 3175, lvl = 28, p = 0.65, cd = 2000, area = true },
}
for _, r in ipairs(RUNAS) do SPELLS[r.nome] = { lvl = r.lvl, mana = 0, g = 1, cd = r.cd, r = 7, p = r.p, runa = r.id } end
PESO_RUNA = { ED = 1, MS = 1, RP = 0.45, EK = 0.2 }

-- pocoes: maior level primeiro
local HP_KNIGHT = { { 48226, 200 }, { 33196, 150 }, { 7643, 130 }, { 239, 80 }, { 236, 50 }, { 266, 1 } }
local MP_MAGO = { { 48225, 200 }, { 33194, 150 }, { 238, 80 }, { 237, 50 }, { 268, 1 } }
local SPIRIT = { { 48224, 200 }, { 33195, 150 }, { 7642, 80 } }
local function lista(a, b)
  local t = {}
  for _, l in ipairs({ a, b }) do for _, x in ipairs(l) do table.insert(t, x) end end
  return t
end

VOCS = {
  EK = {
    nome = "Knight", busca = "knight", id = 1, tema = "aco",
    forte = { "exura gran ico", "exura ico" }, leve = { "exura ico" },
    utura = true, buff = "utito tempo", haste = { "utani hur" }, treino = "exura ico",
    hp = HP_KNIGHT, mp = { { 268, 1 } },
    ataque = { "exori max", "exori gran", "exori min", "exori", "exori mas", "exori ico", "exori hur" },
    especial = { "exori max ico", "exori prime", "exori gran ico" },
    perfil = { hpLeve = 85, hpForte = 65, hpCritico = 40, potHp = 60, potMp = 45, minMobs = 1, manaMin = 5, utito = true, utitoHp = 75, target = "Knight_Box" },
  },
  RP = {
    nome = "Paladin", busca = "paladin", id = 3, tema = "dourado",
    forte = { "exura gran san", "exura san", "exura gran", "exura" }, leve = { "exura san", "exura gran", "exura" },
    utura = true, buff = "utito tempo san", haste = { "utani hur" }, treino = "exura gran",
    hp = lista(SPIRIT, { { 236, 50 }, { 266, 1 } }), mp = lista(SPIRIT, { { 237, 50 }, { 268, 1 } }),
    ataque = { "exori max con", "exori max san", "exevo prime san", "exori gran con", "exori con", "exori san" },
    especial = { "exevo max san", "exevo mas san" },
    perfil = { hpLeve = 92, hpForte = 75, hpCritico = 45, potHp = 70, potMp = 60, minMobs = 1, manaMin = 25, utito = false, utitoHp = 85, target = "Paladin_Lurar_8" },
  },
  ED = {
    nome = "Druid", busca = "druid", id = 2, tema = "esmeralda", mago = true,
    forte = { "exura vita", "exura gran", "exura" }, leve = { "exura gran", "exura" },
    haste = { "utani gran hur", "utani hur" }, escudo = "utamo vita", grupo = "exura gran mas res", sio = "exura sio", sioForte = "exura gran sio", treino = "exura vita",
    hp = { { 266, 1 } }, mp = MP_MAGO,
    ataque = { "exevo max flam", "exevo prime pox", "exevo gran mas mort", "exori zetra", "exevo max vis lux", "exevo gran frigo hur", "exevo tera hur",
      "exevo frigo hur", "exori gran frigo", "exori gran tera", "exori gran vis", "exori frigo", "exori tera", "exori vis", "exori flam", "exori moe ico" },
    especial = { "exevo gran mas frigo", "exevo gran mas tera", "exori max frigo", "exori max tera" },
    perfil = { hpLeve = 90, hpForte = 70, hpCritico = 45, potHp = 30, potMp = 75, minMobs = 1, manaMin = 10, utamo = true, curaGrupo = true, target = "Mago_Distancia" },
  },
  MS = {
    nome = "Sorcerer", busca = "sorcerer", id = 2, tema = "ametista", mago = true,
    forte = { "exura vita", "exura gran", "exura" }, leve = { "exura gran", "exura" },
    haste = { "utani gran hur", "utani hur" }, escudo = "utamo vita", treino = "exura vita",
    hp = { { 266, 1 } }, mp = MP_MAGO,
    ataque = { "exevo max flam", "exevo prime flam", "exevo gran mas mort", "exori zetra", "exevo max vis lux", "exevo gran vis lux", "exevo vis hur",
      "exevo vis lux", "exevo flam hur", "exori gran flam", "exori gran vis", "exori amp vis", "exori flam", "exori vis", "exori mort", "exori frigo", "exori tera" },
    especial = { "exevo gran mas flam", "exevo gran mas vis", "exori max flam", "exori max vis" },
    perfil = { hpLeve = 90, hpForte = 70, hpCritico = 45, potHp = 30, potMp = 75, minMobs = 1, manaMin = 10, utamo = true, target = "Mago_Distancia" },
  },
}
ORDEM_VOC = { "EK", "RP", "ED", "MS" }

-- ajustes que cada vocacao guarda separado
local GUARDA = { hpLeve = 92, hpForte = 75, hpCritico = 45, potHp = 70, potMp = 60, potHpItem = 0, potMpItem = 0, utura = false, utito = false, utitoHp = 85,
  utamo = false, curaGrupo = false, curaGrupoHp = 75, minMobs = 1, manaMin = 25, runa = true, runaArea = true, resets = 0, pvpHp = 92, pvpForte = 88, pvpKite = false, pvpKiteDist = 4 }

if not VOCS[cfg.voc] then cfg.voc = "RP" end
if type(cfg.perfis) ~= "table" then cfg.perfis = {} end
if cfg.versaoForca ~= 1 then -- sempre o golpe mais forte: runas e area entram na disputa, quem decide e o dano
  cfg.versaoForca, cfg.runa, cfg.runaArea, cfg.minMobs = 1, true, true, 1
  for _, p in pairs(cfg.perfis) do p.runa, p.runaArea, p.minMobs = true, true, 1 end
end
if type(cfg.temas) ~= "table" then cfg.temas = { RP = cfg.tema } end
if type(cfg.vocDoChar) ~= "table" then cfg.vocDoChar = {} end
function Pala.voc() return VOCS[cfg.voc] end

-- ---------------------------------------------------------------- elementos
-- F fogo, I gelo, E terra, V energia, D morte, S sagrado. nil = fisico ou desconhecido
local RUNA_EL = { ["SD"] = "D", ["Mega SD"] = "D", ["GFB"] = "F", ["Avalanche"] = "I", ["Thunderstorm"] = "V", ["Stone Shower"] = "E" }
function Pala.elemento(words)
  if RUNA_EL[words] then return RUNA_EL[words] end
  return words:find("flam") and "F" or words:find("frigo") and "I" or (words:find("tera") or words:find("pox")) and "E"
    or words:find("vis") and "V" or words:find("mort") and "D" or words:find(" san") and "S" or nil
end
-- quanto o bicho toma de cada elemento: 0 = imune (nunca usa), abaixo de 1 resiste, acima de 1 e fraco
local BICHOS = {
  ["dragon"] = { F = 0, E = 0.2, I = 1.1, V = 0.8 }, ["dragon hatchling"] = { F = 0, E = 0.2, I = 1.1 },
  ["dragon lord"] = { F = 0, E = 0.2, I = 1.1, V = 0.8 }, ["dragon lord hatchling"] = { F = 0, E = 0.2, I = 1.1 },
  ["frost dragon"] = { I = 0, F = 0, D = 0.9 }, ["frost dragon hatchling"] = { I = 0, F = 0 },
  ["wyrm"] = { V = 0, F = 0.8, I = 1.05, D = 1.05 }, ["elder wyrm"] = { V = 0, F = 0.8, I = 1.05 }, ["fury"] = { F = 0, I = 0.7 },
  ["hydra"] = { E = 0, I = 0.5, V = 1.1 }, ["medusa"] = { E = 0, I = 0.8, V = 1.1, F = 1.05 }, ["serpent spawn"] = { E = 0, I = 0.8, V = 1.1, F = 1.1 },
  ["demon"] = { F = 0, V = 0.5, E = 0.6, D = 0.8, I = 1.12 }, ["fire elemental"] = { F = 0, I = 1.25 }, ["energy elemental"] = { F = 0, V = 0, I = 0, E = 1.15 }, ["ice golem"] = { F = 0, I = 0, D = 0, V = 1.2 }, ["zombie"] = { D = 0, I = 0, V = 0, E = 0, F = 0.5 },
  ["behemoth"] = { E = 0.2, V = 1.1, I = 1.1 }, ["juggernaut"] = { F = 0.7, E = 0.8, I = 1.1, V = 1.05 },
  ["lizard zaogun"] = { E = 0, V = 1.1 }, ["lizard high guard"] = { E = 0.1, V = 1.1, I = 1.1 }, ["lizard legionnaire"] = { E = 0.1, I = 1.1 },
  ["lizard dragon priest"] = { E = 0.1, F = 0.5 }, ["lizard chosen"] = { E = 0.1 }, ["draken warmaster"] = { F = 0.1, E = 0.1 },
  ["giant spider"] = { E = 0, F = 1.1 }, ["poison spider"] = { E = 0, F = 1.1 }, ["tarantula"] = { E = 0.3, F = 1.1 },
  ["dark torturer"] = { F = 0, E = 0.1, I = 1.1 }, ["hellhound"] = { F = 0, E = 0.2, I = 1.1 }, ["hellfire fighter"] = { F = 0, E = 0.5, I = 1.25 },
  ["lost soul"] = { D = 0, E = 0.1, I = 0.5 }, ["betrayed wraith"] = { D = 0, F = 0.5, I = 0.5 }, ["plaguesmith"] = { E = 0, F = 0.9, D = 0.9 },
  ["destroyer"] = { F = 0.7, I = 1.15 }, ["blightwalker"] = { D = 0, E = 0, F = 1.1 }, ["defiler"] = { E = 0, F = 1.1 },
  ["grim reaper"] = { D = 0.2, I = 0.35, F = 1.1, V = 1.1 }, ["nightmare"] = { D = 0, E = 0, I = 1.1 }, ["nightmare scion"] = { D = 0, E = 0, I = 1.1 },
  ["undead dragon"] = { D = 0, E = 0, F = 0.3, I = 0.5 }, ["ghastly dragon"] = { D = 0, E = 0, I = 0.5 },
  ["dawnfire asura"] = { F = 0, I = 1.1 }, ["midnight asura"] = { D = 0.1 }, ["frost flower asura"] = { I = 0 }, ["true dawnfire asura"] = { F = 0 }, ["true frost flower asura"] = { I = 0 },
  ["gazer spectre"] = { F = 0, I = 1.1 }, ["burster spectre"] = { I = 0, V = 1.1 }, ["ripper spectre"] = { E = 0, F = 1.1 },
  ["warlock"] = { V = 0, E = 0.1, F = 0.1, I = 0.1 }, ["phantasm"] = { D = 0, E = 0 }, ["hellspawn"] = { F = 0.6, E = 0.8, I = 1.1 },
  ["burning book"] = { F = 0, I = 1.1 }, ["icecold book"] = { I = 0, F = 1.1 }, ["energetic book"] = { V = 0 }, ["cursed book"] = { E = 0, D = 0.2 },
}
-- nome que ja entrega o elemento, para bicho que nao esta na lista
local PISTAS = {
  { "F", { "fire", "flame", "burning", "inferni", "infernal", "lava", "magma", "blaze", "scorch", "hellhound" } },
  { "I", { "frost", "frozen", "glacial", "icecold", "ice " , "snow", "crystal" } },
  { "V", { "energy", "energetic", "electr", "spark" } },
  { "E", { "poison", "venom", "toxic", "acid", "swamp", "cobra", "serpent" } },
  { "D", { "undead", "skeleton", "ghoul", "ghost", "lich", "lost soul", "wraith", "phantasm", "vampire", "necromancer", "banshee", "mummy", "reaper" } },
}
local lidos = {}
function Pala.conhece(nome, el) return BICHOS[nome] ~= nil and BICHOS[nome][el] ~= nil end
function Pala.fraqueza(nome, el) -- 0 a 1.25; 1 quando nao se sabe
  if not el or not nome then return 1 end
  local t = BICHOS[nome] or lidos[nome]
  if not t then
    t = {}
    for _, p in ipairs(PISTAS) do for _, x in ipairs(p[2]) do if nome:find(x, 1, true) then t[p[1]] = 0.1 end end end
    lidos[nome] = t
  end
  return t[el] or 1
end

-- area gigante dos magos de maior level que este char ja pode: e a preferida quando a mana deixa
local GIGANTES = { "exevo max flam", "exevo gran mas mort", "exevo gran mas flam", "exevo gran mas frigo", "exevo gran mas vis", "exevo gran mas tera" }
RUINS = { ["exevo prime pox"] = true, ["exevo prime flam"] = true } -- medido: 3000 e 4200 de mana para bater menos que uma comum
function Pala.maiorArea(naoServe) -- naoServe(w): este bicho e imune a ela
  local v = Pala.voc()
  for _, w in ipairs(GIGANTES) do
    if lvl() >= SPELLS[w].lvl and (table.contains(v.ataque, w) or table.contains(v.especial, w)) and not Pala.deMolho(w) and not (naoServe and naoServe(w)) then return w end
  end
end

local function guardar()
  local p = {}
  for k in pairs(GUARDA) do p[k] = cfg[k] end
  p.target = TargetBot and TargetBot.getCurrentProfile() or nil
  cfg.perfis[cfg.voc] = p
end
local function perfil(voc)
  local base, salvo, p = VOCS[voc].perfil, cfg.perfis[voc] or {}, {}
  for k, padrao in pairs(GUARDA) do
    if salvo[k] ~= nil then p[k] = salvo[k] elseif base[k] ~= nil then p[k] = base[k] else p[k] = padrao end
  end
  return p, salvo.target or base.target
end

-- UM BOTAO: troca magias, rotacao, cura, pocoes, haste, buff, alvo e visual
function Pala.trocarVoc(voc, motivo)
  if not VOCS[voc] or voc == cfg.voc then return end
  guardar()
  cfg.voc = voc
  local p, target = perfil(voc)
  for k, v in pairs(p) do cfg[k] = v end
  cfg.tema = cfg.temas[voc] or VOCS[voc].tema
  PlayerVocation.id, PlayerVocation.name = VOCS[voc].id, VOCS[voc].nome
  Pala.zerarRecargas()
  for k in pairs(p) do Pala.refresh(k) end
  -- perfil do TargetBot: knight cola, magos ficam a distancia
  if target and target ~= TargetBot.getCurrentProfile() and g_resources.fileExists(configDir .. "/targetbot_configs/" .. target .. ".json") then
    local ligado = TargetBot.isOn()
    TargetBot.setCurrentProfile(target)
    if not ligado then TargetBot.setOff() end
  end
  for _, f in ipairs(Pala.aoTrocarVoc) do f() end
  if Pala.aplicarCena then Pala.aplicarCena(true, "voc") end
  if motivo then Pala.aviso(motivo, "ok") end
  saveConfig()
end
Pala.aoTrocarVoc = {}

-- ---------------------------------------------------------------- descobre a vocacao do char que entrou
local olhou = -10000
local real -- vocacao que o servidor confirmou
function Pala.vocReal() return real end
local function detectar()
  olhou = now
  g_game.look(player)
end
onTextMessage(function(_, text)
  if now - olhou > 4000 then return end
  local t = text:lower()
  if not t:find("^you see yourself") then return end -- so a MINHA descricao: no templo ha outros players em cima
  for _, voc in ipairs(ORDEM_VOC) do
    if t:find(VOCS[voc].busca) then
      olhou, real = -10000, voc
      cfg.vocDoChar[player:getName()] = voc
      if cfg.vocAuto and voc ~= cfg.voc then Pala.trocarVoc(voc, "Char " .. VOCS[voc].nome .. " detectado: tudo ajustado.") end
      return
    end
  end
end)
local function tentar(n)
  if real or n > 6 then return end
  detectar()
  schedule(5000, function() tentar(n + 1) end)
end
schedule(2500, function() tentar(1) end)
