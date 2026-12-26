-- AUTO LOOT POR HUNT: ao trocar de hunt, tira do !autoloot o que era da outra e poe o que ESTA hunt dropa e o !sellall compra.
-- Itens vendiveis: lista do proprio client do Primot. Chance de drop: paginas de itens do site do servidor.
Pala.usarAba("Util")
for k, v in pairs({ lootAuto = true, lootMax = 5, lootEscolha = {}, lootVisto = {} }) do if cfg[k] == nil then cfg[k] = v end end
if type(cfg.lootPego) ~= "table" then cfg.lootPego = {} end
if type(cfg.lootFora) ~= "table" then -- nao vendem no !sellall (voce avisou): ficam de fora, mas da para ligar na lista
  cfg.lootFora = { ["knight armor"] = true, ["medusa shield"] = true, ["warrior helmet"] = true }
end

if type(cfg.lootValorMin) ~= "number" then cfg.lootValorMin = 5000 end
-- o que um char descobriu (nao vende, ou por quanto vende) vale para todos os seus: arquivo nave/precos.json
if cfg.lootForaV3 ~= true then -- a versao anterior marcava "nao vende" ate quando o servidor so tinha pedido para esperar: aprende de novo
  cfg.lootForaV3 = true
  cfg.lootFora = { ["knight armor"] = true, ["medusa shield"] = true, ["warrior helmet"] = true, ["plate legs"] = true }
end
if type(cfg.lootPreco) ~= "table" then cfg.lootPreco = {} end
local ARQ_PRECO = "/bot/" .. modules.game_bot.contentsPanel.config:getCurrentOption().text .. "/nave/precos.json"
local function lerPrecos()
  local ok, t = pcall(function() return g_resources.fileExists(ARQ_PRECO) and json.decode(g_resources.readFileContents(ARQ_PRECO)) end)
  t = ok and type(t) == "table" and t or {}
  if type(t.nao) ~= "table" then t.nao = {} end
  if type(t.preco) ~= "table" then t.preco = {} end
  return t
end
local function aprendi(item, preco) -- preco nil: nao vende
  cfg.lootFora[item], cfg.lootPreco[item] = preco == nil or nil, preco
  local t = lerPrecos()
  if t.preco[item] == preco and (t.nao[item] == true) == (preco == nil) then return end
  t.nao[item], t.preco[item] = preco == nil or nil, preco
  pcall(function() g_resources.writeFileContents(ARQ_PRECO, json.encode(t)) end)
end
macro(10000, function()
  local t = lerPrecos()
  for item in pairs(t.nao) do cfg.lootFora[item] = true end
  for item, v in pairs(t.preco) do cfg.lootPreco[item] = v cfg.lootFora[item] = nil end
end)

local VENDE = { -- nome = { id do client, valor aproximado: so serve para dar prioridade }
  ["amazon armor"] = { 3394, 10000 },
  ["amazon shield"] = { 3437, 10000 },
  ["assassin dagger"] = { 7404, 20000 },
  ["battle axe"] = { 3266, 80 },
  ["battle hammer"] = { 3305, 120 },
  ["blessed shield"] = { 3423, 10000 },
  ["blue robe"] = { 3567, 10000 },
  ["bonelord shield"] = { 3418, 1200 },
  ["boots of haste"] = { 3079, 30000 },
  ["brass armor"] = { 3359, 150 },
  ["bright sword"] = { 3295, 6000 },
  ["clerical mace"] = { 3311, 10000 },
  ["crown armor"] = { 3381, 12000 },
  ["crown helmet"] = { 3385, 2500 },
  ["crown legs"] = { 3382, 12000 },
  ["crown shield"] = { 3419, 8000 },
  ["crusader helmet"] = { 3391, 6000 },
  ["demon armor"] = { 3388, 10000 },
  ["demon shield"] = { 3420, 30000 },
  ["devil helmet"] = { 3356, 1000 },
  ["double axe"] = { 3275, 260 },
  ["dragon hammer"] = { 3322, 2000 },
  ["dragon lance"] = { 3302, 9000 },
  ["dragon scale mail"] = { 3386, 40000 },
  ["dragon slayer"] = { 7402, 15000 },
  ["dreaded cleaver"] = { 7419, 10000 },
  ["dwarven shield"] = { 3425, 100 },
  ["fire axe"] = { 3320, 8000 },
  ["fire sword"] = { 3280, 1000 },
  ["giant sword"] = { 3281, 17000 },
  ["golden armor"] = { 3360, 20000 },
  ["golden boots"] = { 3555, 10000 },
  ["golden legs"] = { 3364, 30000 },
  ["great shield"] = { 3422, 10000 },
  ["guardian halberd"] = { 3315, 11000 },
  ["guardian shield"] = { 3415, 2000 },
  ["halberd"] = { 3269, 400 },
  ["haunted blade"] = { 7407, 8000 },
  ["ice rapier"] = { 3284, 1000 },
  ["knight armor"] = { 3370, 5000 },
  ["knight axe"] = { 3318, 2000 },
  ["knight legs"] = { 3371, 5000 },
  ["magic plate armor"] = { 3366, 90000 },
  ["magic sword"] = { 3288, 10000 },
  ["mastermind shield"] = { 3414, 50000 },
  ["medusa shield"] = { 3436, 9000 },
  ["mystic turban"] = { 3574, 150 },
  ["nightmare blade"] = { 7418, 35000 },
  ["paladin armor"] = { 8063, 15000 },
  ["plate armor"] = { 3357, 400 },
  ["plate legs"] = { 3557, 115 },
  ["royal helmet"] = { 3392, 30000 },
  ["serpent sword"] = { 3297, 900 },
  ["skull helmet"] = { 5741, 40000 },
  ["skull staff"] = { 3324, 6000 },
  ["skullcracker armor"] = { 8061, 18000 },
  ["spike sword"] = { 3271, 240 },
  ["steel boots"] = { 3554, 30000 },
  ["stonecutter axe"] = { 3319, 10000 },
  ["thunder hammer"] = { 3309, 10000 },
  ["tower shield"] = { 3428, 8000 },
  ["two handed sword"] = { 3265, 450 },
  ["vampire shield"] = { 3434, 15000 },
  ["war hammer"] = { 3279, 470 },
  ["warlord sword"] = { 3296, 10000 },
  ["warrior helmet"] = { 3369, 5000 },
}
local DROPS = { -- chance media por monstro da hunt, em %
  asura = { ["demon shield"] = 10, ["fire axe"] = 16.67, ["giant sword"] = 16.67, ["golden legs"] = 0.67, ["knight legs"] = 0.92, ["magic plate armor"] = 0.67, ["mastermind shield"] = 3.33, ["warrior helmet"] = 0.63 },
  behemoth = { ["double axe"] = 10, ["giant sword"] = 90, ["plate armor"] = 2, ["steel boots"] = 35, ["two handed sword"] = 3.2 },
  blightwalker = { ["skull staff"] = 0.5 },
  books_library = { ["dragon scale mail"] = 1.4, ["golden armor"] = 9, ["golden legs"] = 6, ["magic plate armor"] = 6, ["royal helmet"] = 3.33 },
  cobra = { ["demon shield"] = 15, ["fire axe"] = 25, ["giant sword"] = 25, ["golden legs"] = 1, ["magic plate armor"] = 1, ["mastermind shield"] = 5 },
  cyclops = { ["battle hammer"] = 1.67, ["double axe"] = 0.4, ["halberd"] = 0.55 },
  dark_torturer = { ["haunted blade"] = 0.3, ["skull helmet"] = 0.16, ["skull staff"] = 0.22, ["steel boots"] = 1.85, ["tower shield"] = 0.2 },
  darklight = { ["dragon hammer"] = 1, ["plate legs"] = 6, ["serpent sword"] = 1 },
  demon_1 = { ["demon shield"] = 25, ["devil helmet"] = 1.2, ["fire axe"] = 28.7, ["giant sword"] = 25, ["golden legs"] = 10, ["ice rapier"] = 0.67, ["magic plate armor"] = 10, ["mastermind shield"] = 10 },
  demon_2 = { ["demon shield"] = 25, ["devil helmet"] = 1.2, ["fire axe"] = 28.7, ["giant sword"] = 25, ["golden legs"] = 10, ["ice rapier"] = 0.67, ["magic plate armor"] = 10, ["mastermind shield"] = 10 },
  dragon = { ["double axe"] = 1.5, ["dragon hammer"] = 1, ["plate legs"] = 6, ["serpent sword"] = 1 },
  dragon_lord = { ["dragon scale mail"] = 100, ["dragon slayer"] = 100, ["fire sword"] = 100, ["royal helmet"] = 100, ["tower shield"] = 100 },
  falcon = { ["blue robe"] = 0.3, ["golden armor"] = 0.5, ["knight armor"] = 0.3, ["mastermind shield"] = 0.5 },
  frost_dragon = { ["dragon scale mail"] = 95, ["dragon slayer"] = 70, ["ice rapier"] = 0.65, ["royal helmet"] = 100, ["tower shield"] = 95 },
  gazer_spectre = { ["golden legs"] = 2, ["magic plate armor"] = 1, ["mastermind shield"] = 3 },
  ghastly_undead = { ["dragon slayer"] = 0.4, ["golden armor"] = 0.33, ["knight armor"] = 1.75, ["plate legs"] = 24, ["royal helmet"] = 0.38, ["skull helmet"] = 0.05, ["skullcracker armor"] = 0.1 },
  giant_spider = { ["knight armor"] = 0.37, ["knight legs"] = 1.12, ["plate armor"] = 8.33, ["plate legs"] = 8.33, ["two handed sword"] = 5 },
  grim_reaper = { ["boots of haste"] = 11.67, ["crown helmet"] = 26.67, ["knight legs"] = 11.44, ["nightmare blade"] = 21.67, ["skullcracker armor"] = 21.67 },
  guzzlemaw = { ["assassin dagger"] = 0.67, ["boots of haste"] = 0.12, ["haunted blade"] = 2.16, ["nightmare blade"] = 0.73, ["two handed sword"] = 2.13 },
  hellhound = { ["giant sword"] = 2.5, ["knight axe"] = 3 },
  hero_bonebeast = { ["crown armor"] = 4.5, ["crown legs"] = 2, ["crown shield"] = 5, ["crown helmet"] = 6.25, ["fire sword"] = 0.38, ["plate armor"] = 2.83, ["two handed sword"] = 3.77, ["war hammer"] = 1.25 },
  hydra = { ["boots of haste"] = 42, ["knight armor"] = 100, ["medusa shield"] = 60, ["royal helmet"] = 60, ["warrior helmet"] = 13 },
  hydra_medusa = { ["boots of haste"] = 21, ["knight armor"] = 51.3, ["medusa shield"] = 31.3, ["royal helmet"] = 30, ["warrior helmet"] = 6.5 },
  infernal_demon = { ["demon shield"] = 12.88, ["devil helmet"] = 0.6, ["fire axe"] = 14.35, ["giant sword"] = 13.5, ["golden legs"] = 5.6, ["magic plate armor"] = 5.6, ["mastermind shield"] = 5.65 },
  inferniarch = { ["demon shield"] = 25, ["fire axe"] = 25, ["giant sword"] = 25, ["golden legs"] = 10, ["magic plate armor"] = 10, ["mastermind shield"] = 10 },
  lizard = { ["tower shield"] = 1.4 },
  lost_soul_mean = { ["golden legs"] = 4, ["magic plate armor"] = 2.5, ["mastermind shield"] = 5 },
  medusa_serpent = { ["crown armor"] = 0.25, ["knight armor"] = 1.3, ["medusa shield"] = 1.3, ["royal helmet"] = 0.05, ["tower shield"] = 0.41, ["warrior helmet"] = 0.5 },
  plaguesmith = { ["battle hammer"] = 10, ["dreaded cleaver"] = 0.41, ["giant sword"] = 0.84, ["knight legs"] = 3, ["plate armor"] = 2.17, ["skull helmet"] = 0.06, ["steel boots"] = 1.06, ["two handed sword"] = 10.75, ["war hammer"] = 1.25 },
  spectral = { ["demon shield"] = 15, ["fire axe"] = 25, ["giant sword"] = 25, ["golden legs"] = 1, ["magic plate armor"] = 1, ["mastermind shield"] = 5 },
  warlock = { ["blue robe"] = 2, ["golden armor"] = 0.2, ["skull staff"] = 3 },
  werelion = { ["golden armor"] = 50, ["knight armor"] = 60, ["mastermind shield"] = 50 },
  weretiger = { ["dragon scale mail"] = 1.4, ["golden armor"] = 9, ["golden legs"] = 6, ["magic plate armor"] = 6, ["royal helmet"] = 3.33 },
  wyrm_fury = { ["assassin dagger"] = 0.05, ["golden legs"] = 0.23, ["steel boots"] = 0.5 },
}

-- ---------------------------------------------------------------- qual hunt e o que pegar nela
local function lider() return Pala.liderLoot and Pala.liderLoot() end
local ultimaHunt = cfg.lootHunt
local function hunt()
  local a = storage._configs.cavebot_configs.selected
  if Pala.cacando() or not isInPz() then ultimaHunt = a end
  return ultimaHunt
end
local function visto(h) return type(cfg.lootVisto[h]) == "table" and cfg.lootVisto[h] or nil end
local function chance(h, item)
  local v = visto(h)
  if v and v.kills >= 60 then return (v.itens[item] or 0) / v.kills * 100 end -- o que caiu de verdade vale mais que o site
  return DROPS[h] and DROPS[h][item] or v and v.kills >= 15 and (v.itens[item] or 0) / v.kills * 100 or 0
end
local function valorDe(item) return tonumber(cfg.lootPreco[item]) or VENDE[item][2] end -- o preco que o servidor pagou vale mais que o da tabela
local function candidatos(h)
  local l, tem = {}, {}
  local function por(item)
    if tem[item] or not VENDE[item] then return end
    tem[item] = true
    local c = chance(h, item)
    if c > 0 or DROPS[h] and DROPS[h][item] then table.insert(l, { item = item, chance = c, valor = c / 100 * valorDe(item) }) end
  end
  for item in pairs(DROPS[h] or {}) do por(item) end
  for item in pairs(visto(h) and visto(h).itens or {}) do por(item) end
  table.sort(l, function(a, b) if a.valor ~= b.valor then return a.valor > b.valor end return a.item < b.item end)
  return l
end
local function pega(h, c, melhor)
  local minha = cfg.lootEscolha[h]
  if type(minha) == "table" and minha[c.item] ~= nil then return minha[c.item] end -- voce ligou ou desligou na lista
  if cfg.lootFora[c.item] or valorDe(c.item) < cfg.lootValorMin then return false end -- item barato so enche a cap
  return c.valor >= melhor * 0.05 and c.valor >= 20 -- quase nao cai ou nao vale o peso: deixa no chao
end
function Pala.lootDaHunt(h)
  local l, melhor = {}, 0
  local cs = candidatos(h)
  for _, c in ipairs(cs) do if not cfg.lootFora[c.item] and valorDe(c.item) >= cfg.lootValorMin then melhor = math.max(melhor, c.valor) end end
  for _, c in ipairs(cs) do if #l < cfg.lootMax and pega(h, c, melhor) then table.insert(l, c.item) end end
  return l
end
local function desejado()
  local L = lider()
  if L then return L.hunt, L.itens end -- MC da nave: a mesma lista do lider
  local h = hunt()
  if not h then return end
  local l = Pala.lootDaHunt(h)
  if #l == 0 and not DROPS[h] and not visto(h) then return end -- hunt desconhecida: nao mexe ate aprender
  return h, l
end
function Pala.lootAtual() return cfg.lootHunt, cfg.lootLista end

-- ---------------------------------------------------------------- conversa com o servidor
local passo, enviado, resposta, tentativas, espera, alvo = nil, 0, "", 0, 0, nil
local function anota(t) Pala.arquivo("loot.txt", t) end
local function ouvir(texto)
  if type(texto) ~= "string" then return end
  local t = texto:lower()
  if not passo or now - enviado > 4000 then return end
  if t:find("wait a few seconds") or t:find("aguarde") or t:find("espere") then espera = now + 2500 passo.repetir = true return end
  if t:find("autoloot colleted") or t:find("^loot of") or not (t:find("loot") or t:find("adicionad") or t:find("removid")) then return end
  resposta = resposta .. " " .. t
  anota("servidor: " .. texto:sub(1, 600))
end
onTextMessage(function(_, texto) ouvir(texto) end)
if onGameEditText then onGameEditText(function(_, _, _, texto) ouvir(texto) end) end
if onModalDialog then onModalDialog(function(_, titulo, msg) ouvir(tostring(titulo) .. " " .. tostring(msg)) end) end

local function mandar(nome, comando)
  passo, enviado, resposta = { nome = nome, comando = comando }, now, ""
  anota("eu: " .. comando)
  say(comando)
end
local adicionar
local function remover(lista) -- o comando aceita varios de uma vez
  if #lista == 0 then return adicionar() end
  mandar("remove", "!autoloot remove, " .. table.concat(lista, ", "))
end
adicionar = function()
  local falta = {}
  for _, x in ipairs(alvo.itens) do if not table.contains(cfg.lootLista or {}, x) then table.insert(falta, x) end end
  if #falta == 0 then resposta = "adicionados" passo = { nome = "add" } enviado = now - 3000 return end
  mandar("add", "!autoloot add, " .. table.concat(falta, ", "))
end
local function igual(a, b)
  if not a or not b or #a ~= #b then return false end
  for _, x in ipairs(a) do if not table.contains(b, x) then return false end end
  return true
end

macro(300, function()
  if not cfg.lootAuto or hppercent() <= 0 then return end
  if passo then
    if passo.repetir then
      if now >= espera then tentativas = tentativas + 1 if tentativas > 8 then passo, espera = nil, now + 60000 else mandar(passo.nome, passo.comando) end end
      return
    end
    if now - enviado < (resposta ~= "" and 2300 or 3000) then return end -- o servidor recusa dois comandos em menos de 2s
    local nome, r = passo.nome, resposta
    passo = nil
    if nome == "clear" then cfg.lootLista = {} return adicionar()
    elseif nome == "remove" then return adicionar()
    elseif nome == "add" then
      cfg.lootHunt, cfg.lootLista, tentativas = alvo.hunt, alvo.itens, 0
      local ok = r:find("adicionad") or r:find("added")
      local erro = r:match("erros?: *(.-)%.") or ""
      if ok and (erro == "" or erro:find("nenhum")) then
        Pala.aviso("Auto loot: " .. (#alvo.itens > 0 and table.concat(alvo.itens, ", ") or "nada para vender nesta hunt"), "ok")
      else
        Pala.aviso("Auto loot nao aceitou tudo. Veja a aba Util.", "perigo")
      end
      saveConfig()
      espera = now + 5000
    end
    return
  end
  if now < espera then return end
  local h, itens = desejado()
  if not h or not itens or igual(itens, cfg.lootLista) and cfg.lootHunt then
    if h and itens then cfg.lootHunt = h end
    espera = now + 2000
    return
  end
  alvo, tentativas = { hunt = h, itens = itens }, 0
  if cfg.lootLista then
    local sai = {}
    for _, x in ipairs(cfg.lootLista) do if not table.contains(itens, x) then table.insert(sai, x) end end
    return remover(sai)
  end
  mandar("clear", "!autoloot clear") -- primeira vez: comeca do zero. Nunca usar "!autoloot" sozinho: abre uma janela na tela
end)

-- ---------------------------------------------------------------- aprende: o que cai em cada hunt
onTextMessage(function(_, texto)
  local t = texto:lower()
  if not t:find("^loot of") then return end
  local h = hunt()
  local L = lider()
  if L then h = L.hunt end
  if not h or isInPz() then return end
  local v = visto(h)
  if not v then v = { kills = 0, itens = {} } cfg.lootVisto[h] = v end
  v.kills = v.kills + 1
  for item in pairs(VENDE) do if t:find(item, 1, true) then v.itens[item] = (v.itens[item] or 0) + 1 end end
  if v.kills > 3000 then -- media que acompanha mudancas e nao cresce sem fim
    v.kills = math.floor(v.kills / 2)
    for k, n in pairs(v.itens) do v.itens[k] = n / 2 end
  end
end)

-- ---------------------------------------------------------------- aprende: o que o !sellall compra e por quanto
-- So vale quando o servidor confirma: "You sold all items, gain 40000 gold by sell loots!". Sumiu da bp = vende (e, se foi so ele, sai o preco).
-- Continuou la depois de 3 vendas confirmadas = nao vende
local fotos, sobrou, somas = {}, {}, {}
local function foto()
  local f = { t = now }
  for item, v in pairs(VENDE) do local n = itemAmount(v[1]) if n > 0 then f[item] = n end end
  return f
end
macro(500, function() table.insert(fotos, foto()) if #fotos > 5 then table.remove(fotos, 1) end end)
local ultimaVenda = -1e9
local joguei = {} -- item -> quando foi para o chao: sumiu da bp, mas nao foi vendido
onTextMessage(function(_, texto)
  local v = texto:lower():match("gain ([%d%.,]+) gold by sell")
  if not v or now - ultimaVenda < 1000 then return end
  ultimaVenda = now
  local total = tonumber((v:gsub("[%.,]", ""))) or 0
  local antes = {}
  for _, f in ipairs(fotos) do if now - f.t < 2600 then for item, n in pairs(f) do if item ~= "t" then antes[item] = math.max(antes[item] or 0, n) end end end end
  schedule(300, function()
    local vendidos, qual, quantos = 0, nil, 0
    local agora = foto()
    for item, a in pairs(antes) do
      local d = agora[item] or 0
      if d < a and now - (joguei[item] or -1e9) < 8000 then sobrou[item] = nil -- fui eu que joguei no chao
      elseif d < a then
        vendidos, qual, quantos, sobrou[item] = vendidos + 1, item, a - d, nil
        if type(cfg.lootPego) == "table" then cfg.lootPego[item] = nil end
        if cfg.lootFora[item] and not (item == "knight armor" or item == "medusa shield" or item == "warrior helmet" or item == "plate legs" or item == "knight legs") then aprendi(item, cfg.lootPreco[item] or VENDE[item][2]) end
      else
        sobrou[item] = (sobrou[item] or 0) + 1
        local pego = type(cfg.lootPego) == "table" and cfg.lootPego[item] or 0
        if (sobrou[item] >= 3 and d >= 3 or sobrou[item] >= 8 and pego > 0) and not cfg.lootFora[item] then
          sobrou[item] = nil
          aprendi(item, nil)
          if d >= 3 then cfg.lootPego[item] = math.max(pego, d) end -- 3 ou mais iguais que o !sellall deixou: e loot antigo, vai para o chao
          anota("o !sellall nao compra: " .. item .. " (" .. d .. " na bp depois de 3 vendas)")
          Pala.aviso("O !sellall nao compra " .. item .. ". Tirei do auto loot.")
        end
      end
    end
    if vendidos == 1 and total > 0 then -- so um tipo saiu: preco dele. Vale quando 2 vendas dao a mesma conta
      local p = math.floor(total / quantos + 0.5)
      if somas[qual] == p and cfg.lootPreco[qual] ~= p then aprendi(qual, p) anota(qual .. " vende por " .. p) end
      somas[qual] = p
    end
  end)
end)

-- ---------------------------------------------------------------- jogar fora
-- O que o !sellall nao compra so ocupa bp e cap: vai para o chao. So joga o que o AUTO LOOT pegou (conta pela mensagem do servidor),
-- entao item seu do mesmo tipo fica. "Nunca vender" tambem protege. Nunca em PZ nem brigando com player
if cfg.lootJogar == nil then cfg.lootJogar = true end
onTextMessage(function(_, texto)
  local l = texto:lower():match("autoloot colleted: *(.+)")
  if not l then return end
  for parte in l:gmatch("[^,]+") do
    parte = parte:gsub("^%s*and ", " "):gsub("[%.%s]+$", "")
    local n, nome = parte:match("^%s*(%d+)x? (.+)$")
    nome = nome or parte:gsub("^%s*an? ", ""):gsub("^%s+", "")
    if VENDE[nome] then cfg.lootPego[nome] = math.min(200, (cfg.lootPego[nome] or 0) + (tonumber(n) or 1)) end
  end
end)
local LIXO = { "plate legs", "knight armor", "medusa shield", "warrior helmet", "tower shield", "dragon slayer" }
if not cfg.lootLixoV1 then -- o que ja sobrou hoje na bp veio do auto loot de antes desta conta existir
  schedule(8000, function()
    cfg.lootLixoV1 = true
    for _, item in ipairs(LIXO) do if cfg.lootFora[item] and table.contains({ "plate legs", "tower shield", "dragon slayer" }, item) then cfg.lootPego[item] = math.max(cfg.lootPego[item] or 0, itemAmount(VENDE[item][1])) end end
  end)
end
if not cfg.lootLixoV2 then schedule(8000, function() cfg.lootLixoV2 = true local n = itemAmount(VENDE["knight legs"][1]) if cfg.lootFora["knight legs"] and n >= 3 then cfg.lootPego["knight legs"] = n end end) end
-- Quanto deste item, dos que estao a vista, pode ir para o chao. 3 ou mais iguais que o !sellall nao compra so podem ser loot
local ID_FORA = {} -- id -> nome
for nome, v in pairs(VENDE) do ID_FORA[v[1]] = nome end
local function podeJogar(id)
  local item = ID_FORA[id]
  if not item or not cfg.lootFora[item] or (cfg.raros or ""):lower():find(item, 1, true) then return 0 end
  local n = itemAmount(id)
  if n >= 3 then cfg.lootPego[item] = math.max(cfg.lootPego[item] or 0, n) end -- assim as 2 ultimas tambem saem
  return math.min(n, cfg.lootPego[item] or 0), item
end
local function podeAgora() return cfg.lootJogar and cfg.lootAuto and not isInPz() and hppercent() >= 60 and not Pala.emPvp and not Pala.revidando() end
local jogou, tentei = -1e9, {}
local function jogarUm() -- joga um item da vez; true enquanto ainda tem o que jogar
  local espera = false
  for _, c in pairs(getContainers()) do
    for _, it in ipairs(c:getItems()) do
      local id = it:getId()
      local n, item = podeJogar(id)
      if n > 0 then
        if (tentei[id] or -1e9) < now and now - jogou >= 500 then
          jogou, tentei[id] = now, now + 700
          local antes = itemAmount(id)
          joguei[item] = now
          g_game.move(it, pos(), math.min(n, it:getCount()))
          schedule(650, function()
            local saiu = antes - itemAmount(id)
            if saiu > 0 then cfg.lootPego[item] = math.max(0, (cfg.lootPego[item] or 0) - saiu)
            else tentei[id] = now + 15000 end -- o servidor recusou: tenta mais tarde
          end)
          return true
        end
        if (tentei[id] or -1e9) < now + 1500 then espera = true end
      end
    end
  end
  return espera
end

-- FAXINA: com a mochila principal cheia o loot cai nas de dentro, que ficam fechadas. De tempos em tempos abre cada uma, joga fora o que
-- nao vende e fecha de novo. As que ja estavam abertas por voce ficam como estao
local faxina, ultimaFaxina = nil, now - 300000 + 25000 -- a primeira, 25 s depois de carregar
local function abertas() local l, n = {}, 0 for _, c in pairs(getContainers()) do l[c:getId()] = c n = n + 1 end return l, n end
local function acabarFaxina()
  local ab = abertas()
  for _, x in ipairs(faxina.pilha) do if x.minha and ab[x.id] then pcall(function() g_game.close(ab[x.id]) end) end end
  if faxina.jogados > 0 then anota("faxina: joguei fora " .. faxina.jogados .. " itens que o !sellall nao compra, em " .. faxina.abriu .. " mochilas") end
  faxina, ultimaFaxina = nil, now
end
function Pala.faxinaAgora()
  if isInPz() then return Pala.aviso("Saia da area protegida: o lixo vai para o chao da hunt.") end
  ultimaFaxina = now - 300000
  Pala.aviso("Limpando as mochilas...", "ok")
end
macro(250, function()
  if not podeAgora() then if faxina then acabarFaxina() ultimaFaxina = now - 240000 end return end
  local antes = jogou
  local tem = jogarUm()
  if faxina and jogou ~= antes then faxina.jogados = faxina.jogados + 1 end
  if not faxina then
    if tem or now - ultimaFaxina < 300000 or not Pala.temBackpackAberta() then return end
    faxina = { fila = {}, pilha = {}, jogados = 0, abriu = 0, ini = now }
    for _, c in pairs(getContainers()) do table.insert(faxina.fila, c:getId()) end
    return
  end
  if now - faxina.ini > 150000 then return acabarFaxina() end
  if tem or now - jogou < 700 or now - (faxina.espera or -1e9) < 450 then return end -- ainda jogando, ou acabei de mexer
  local ab, quantas = abertas()
  local x = faxina.pilha[#faxina.pilha]
  if not x then
    local id = table.remove(faxina.fila, 1)
    if not id then return acabarFaxina() end
    table.insert(faxina.pilha, { id = id, prox = 1 })
    return
  end
  local c = ab[x.id]
  if not c then -- ainda nao abriu, ou o servidor recusou
    if not x.abri or now - x.abri > 2500 then table.remove(faxina.pilha) end
    return
  end
  if x.minha and not x.olhei then x.olhei, faxina.espera = now, now return end -- acabou de abrir: o jogarUm ve o que tem dentro
  local k = 0
  for _, it in ipairs(c:getItems()) do -- a proxima mochila de dentro desta
    if it:isContainer() then
      k = k + 1
      if k == x.prox then
        x.prox = k + 1
        if #faxina.pilha < 4 and faxina.abriu < 12 and quantas < 14 then
          local id = g_game.open(it, nil)
          faxina.abriu, faxina.espera = faxina.abriu + 1, now
          if type(id) == "number" and id >= 0 then table.insert(faxina.pilha, { id = id, prox = 1, minha = true, abri = now }) end
        end
        return
      end
    end
  end
  if x.minha then pcall(function() g_game.close(c) end) faxina.espera = now end
  table.remove(faxina.pilha)
end)

-- ---------------------------------------------------------------- painel
Pala.titulo("Auto loot por hunt", true)
Pala.switch("lootJogar", "Jogar fora o que nao vende", "Loot que o !sellall nao compra vai para o chao. So o que o auto loot pegou. O que estiver em Nunca vender fica")
Pala.switch("lootAuto", "Trocar loot sozinho", "Ao mudar de hunt, troca os itens do !autoloot pelos que ela dropa e o !sellall compra")
Pala.slider("lootMax", "Maximo de itens: %d", 1, 10)
Pala.slider("lootValorMin", "So acima de %d gold", 0, 30000)
local info = Pala.texto("")
local caixa = setupUI([[
Panel
  layout:
    type: verticalBox
    fit-children: true
]])
local linhas, feitas = {}, nil
local function mostrar()
  local L, h = lider(), hunt()
  local cs = not L and h and candidatos(h) or {}
  local agora = L and L.itens or h and Pala.lootDaHunt(h) or {}
  local t = L and "Lista do lider:\n" .. table.concat(agora, "\n") or h and "Hunt: " .. h or "Entre em uma hunt"
  if info:getText() ~= t then info:setText(t) end
  local nomes = {}
  for i = 1, math.min(10, #cs) do table.insert(nomes, cs[i].item) end
  local chave = tostring(h) .. "|" .. table.concat(nomes, ",")
  if chave ~= feitas then
    feitas = chave
    for _, w in pairs(linhas) do w:destroy() end
    linhas = {}
    for _, item in ipairs(nomes) do
      local w = setupUI([[
TyrLinha
  UIWidget
    id: pino
    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter
    margin-right: 6
    width: 28
    height: 14
    phantom: true
]], caixa)
      w:setText(item)
      w:setTooltip("Clique para pegar ou nao este item nesta hunt")
      w.onClick = function()
        if type(cfg.lootEscolha[h]) ~= "table" then cfg.lootEscolha[h] = {} end
        cfg.lootEscolha[h][item] = not table.contains(Pala.lootDaHunt(h), item)
        espera = 0
        mostrar()
      end
      linhas[item] = w
    end
  end
  for item, w in pairs(linhas) do
    local on = table.contains(agora, item)
    w.pino:setImageSource(Pala.img .. (on and "sw_on" or "sw_off"))
    w:setColor(on and "#ffffff" or "#8f8f99")
  end
end
Pala.botao("Aplicar agora", function() cfg.lootLista = nil espera = 0 Pala.aviso("Arrumando o auto loot...") end)
Pala.botao("Voltar ao automatico", function()
  local h = hunt()
  if h then cfg.lootEscolha[h] = nil end
  espera = 0
  mostrar()
end):setTooltip("Esquece os itens que voce ligou ou desligou nesta hunt")
macro(1500, mostrar)

-- fecha a janela de ajuda do autoloot que a versao anterior deixou aberta
schedule(500, function()
  pcall(function()
    for _, w in ipairs(g_ui.getRootWidget():getChildren()) do
      if w:getText() == "For Your Information" then w:destroy() end
    end
  end)
end)
