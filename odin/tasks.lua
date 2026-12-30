-- MODO TASK: escolhe a hunt que fecha mais rapido as tasks que faltam. Cada task pronta da 1 ponto permanente (HP, MP, dano ou exp).
-- A lista, o progresso e os pontos vem do proprio servidor, pela janela de Tasks do client (opcode 215): nada aqui e adivinhado.
-- Comeca DESLIGADO. Ligado, ele so muda a nota das hunts: a viagem, o PK, a hunt cheia e a stamina continuam com o piloto.
Pala.usarAba("Cave")
if cfg.modoTask == nil then cfg.modoTask = false end
if cfg.taskJeito ~= "rapida" and cfg.taskJeito ~= "meio" and cfg.taskJeito ~= "gold" then cfg.taskJeito = "meio" end
-- a 28-12-h passou o jeito para "rapida" pensando em boss point; o dono quer boss COIN, que vem da missao diaria e dos bosses, nao das tasks. Volta ao que era
if cfg.taskTokenV1 and not cfg.taskTokenV2 and cfg.taskJeito == "rapida" then cfg.taskJeito = "meio" end
cfg.taskTokenV1, cfg.taskTokenV2 = nil, true
if type(cfg.taskPular) ~= "table" then cfg.taskPular = {} end
if type(cfg.taskRitmo) ~= "table" then cfg.taskRitmo = {} end -- "hunt|task" -> kills por hora que contaram de verdade
if type(cfg.taskRuim) ~= "table" then cfg.taskRuim = {} end
if type(cfg.taskPonto) ~= "string" then cfg.taskPonto = "eu" end
local EU = player:getName()
local OPCODE = 215
local function anota(t) Pala.arquivo("task.txt", t) end

-- ---------------------------------------------------------------- o que tem em cada hunt (contado no jogo; quando a medicao do char for boa, vale a dele)
local MOBS = {
  cyclops = { cyclops = 37, ["cyclops drone"] = 37, ["cyclops smith"] = 26 }, dragon = { dragon = 100 }, giant_spider = { ["giant spider"] = 56, tarantula = 19, ["poison spider"] = 25 },
  hero_bonebeast = { hero = 86, bonebeast = 14 }, dragon_lord = { ["dragon lord"] = 100 }, frost_dragon = { ["frost dragon"] = 95, ["frost dragon hatchling"] = 5 }, hydra = { hydra = 100 },
  spectral = { ["spectral bonelord"] = 40, ["spectral scarab"] = 30, ["spectral braindeath"] = 30 }, wyrm_fury = { fury = 51, wyrm = 49 }, warlock = { warlock = 82, ["stone golem"] = 18 },
  lizard = { ["lizard high guard"] = 40, ["lizard zaogun"] = 21, ["lizard legionnaire"] = 17, ["lizard dragon priest"] = 12, ["dragon hatchling"] = 10 },
  demon_1 = { demon = 78, ["fire elemental"] = 22 }, demon_2 = { demon = 87, ["fire elemental"] = 13 }, behemoth = { behemoth = 100 }, medusa_serpent = { medusa = 50, ["serpent spawn"] = 50 },
  hydra_medusa = { hydra = 50, medusa = 40, ["serpent spawn"] = 10 }, grim_reaper = { ["grim reaper"] = 72, nightmare = 17, ["nightmare scion"] = 11 }, ghastly_undead = { ["undead dragon"] = 59, ["ghastly dragon"] = 41 },
  dark_torturer = { ["dark torturer"] = 68, ["lost soul"] = 19, ["betrayed wraith"] = 13 }, plaguesmith = { plaguesmith = 72, destroyer = 28 }, asura = { ["midnight asura"] = 68, ["dawnfire asura"] = 28, hellspawn = 4 },
  guzzlemaw = { frazzlemaw = 98, guzzlemaw = 2 }, lost_soul_mean = { ["freakish lost soul"] = 49, ["mean lost soul"] = 35, ["flimsy lost soul"] = 16 }, blightwalker = { blightwalker = 75, ["grim reaper"] = 25 },
  cobra = { ["cobra scout"] = 41, ["cobra assassin"] = 34, ["cobra vizier"] = 25 }, falcon = { ["falcon knight"] = 66, ["falcon paladin"] = 34 },
  inferniarch = { ["broodrider inferniarch"] = 62, ["sineater inferniarch"] = 24, ["gorger inferniarch"] = 14 }, hellhound = { juggernaut = 41, hellhound = 30, ["hellfire fighter"] = 29 }, gazer_spectre = { ["gazer spectre"] = 100 },
  bulltaur_brute = { ["bulltaur forgepriest"] = 38, ["bulltaur brute"] = 34, ["bulltaur alchemist"] = 28 }, vexclaw = { hellflayer = 57, vexclaw = 43 }, werelion = { werelion = 40, werelioness = 30, ["white lion"] = 30 },
  weretiger = { werepanther = 33, ["white weretiger"] = 26, werecrocodile = 23, weretiger = 18 }, breach_brood = { ["breach brood"] = 50, ["dread intruder"] = 50 }, many_faces = { ["many faces"] = 100 },
  emerald_tortoise = { ["emerald tortoise"] = 25, undertaker = 15, ["hulking prehemot"] = 15, ["mercurial menace"] = 15, mantosaurus = 10, headpecker = 10, sabretooth = 10 }, issavi_lamassu = { lamassu = 60, manticore = 20, gryphon = 20 },
  books_library = { ["energetic book"] = 37, ["animated feather"] = 33, ["squid warden"] = 30 }, infernal_demon = { ["infernal demon"] = 40, brachiodemon = 30, ["infernal phantom"] = 30 },
  rotten_golem = { ["rotten golem"] = 40, ["branchy crawler"] = 30, ["mould phantom"] = 30 }, bony_sea_devil = { ["bony sea devil"] = 50, ["turbulent elemental"] = 50 }, darklight = { ["darklight matter"] = 60, converter = 40 },
  rotten_maggot = { ["rotten man-maggot"] = 50, ["bloated man-maggot"] = 50 }, devovorga = { ["weakened devovorga"] = 100 }, crypt = { ["crypt fiend"] = 50, ["crypt mage"] = 50 },
}
-- bichos por hora medidos no jogo com chars de level 460 a 610. Vale ate o seu char ter a medida dele
local KILLS = { cyclops = 2000, dragon = 5000, giant_spider = 6000, hero_bonebeast = 2100, dragon_lord = 2100, frost_dragon = 2100, hydra = 2700, spectral = 1500, wyrm_fury = 4000, lizard = 7000, demon_1 = 3200, demon_2 = 2000,
  medusa_serpent = 3000, hydra_medusa = 2700, grim_reaper = 3100, ghastly_undead = 3000, dark_torturer = 2500, plaguesmith = 3200, asura = 1200, guzzlemaw = 2200, lost_soul_mean = 2600, cobra = 1500, falcon = 720, bulltaur_brute = 2600,
  vexclaw = 1500, weretiger = 1500, blightwalker = 2200, gazer_spectre = 2300, hellhound = 1100 }

-- ---------------------------------------------------------------- o que o servidor manda
local L = { lista = {}, porId = {}, resumo = nil, pontos = nil, em = -1e9 }
local mudou = true -- refaz as contas
local bichos = {} -- nome do bicho -> { tasks }
local ganhou = {} -- id -> kills que contaram desde a ultima anotacao
local ultimoAviso = {}
local pediu, tentou = -1e9, 0
local function pontosDe(d)
  if type(d) ~= "table" or d.points == nil then return end
  L.pontos = { tem = tonumber(d.points) or 0, ganhos = tonumber(d.earned) or 0, usados = tonumber(d.spent) or 0, bonus = type(d.bonus) == "table" and d.bonus or {} }
end
local function curta(t) return (tostring(t.name):gsub(" %+%d+$", "")) end -- "Nightmare Scion +2" vira "Nightmare Scion"; o resto dos bichos fica na dica do mouse
local function falta(t) return t.done and 0 or math.max(0, (tonumber(t.required) or 0) - (tonumber(t.kills) or 0)) end
local function pronta(t)
  if ultimoAviso[t.id] then return end
  ultimoAviso[t.id] = true
  anota("PRONTA: " .. tostring(t.name))
  Pala.aviso("TASK PRONTA: " .. curta(t):upper() .. "! +1 ponto para usar.", "ok")
  schedule(1500, function() Pala.taskPedir() end)
end
local function entender(j)
  if type(j) ~= "table" then return end
  local d = j.data
  if j.action == "begin" then
    L.nova, L.resumo = true, type(d) == "table" and d or {} -- a lista antiga vale ate a nova chegar
    pontosDe(d)
  elseif j.action == "append" and type(d) == "table" then
    if L.nova then L.nova, L.lista, L.porId, bichos, tentou = nil, {}, {}, {}, 0 end
    for _, t in ipairs(d) do
      if type(t) == "table" and t.id then
        local v = L.porId[t.id]
        if v then for k, x in pairs(t) do v[k] = x end else table.insert(L.lista, t) L.porId[t.id] = t v = t end
        for _, m in ipairs(type(v.monsters) == "table" and v.monsters or {}) do
          m = tostring(m):lower()
          bichos[m] = bichos[m] or {}
          if not table.contains(bichos[m], v) then table.insert(bichos[m], v) end
        end
      end
    end
    L.em = now
  elseif j.action == "update" and type(d) == "table" and d.id then
    if L.resumo and d.completed then L.resumo.completed = d.completed end
    local t = L.porId[d.id]
    if not t then return end
    local antes, feita = tonumber(t.kills) or 0, t.done
    t.kills, t.required, t.done = d.kills, d.required or t.required, d.done
    ganhou[t.id] = (ganhou[t.id] or 0) + math.max(0, (tonumber(d.kills) or 0) - antes)
    if t.done and not feita then pronta(t) end
    if feita == t.done and now - L.em < 5000 then return end -- um bicho a mais nao muda a escolha
    L.em = now
  elseif j.action == "points" then pontosDe(d) else return end
  mudou = true
end
-- o client ja tem quem ouve este canal (a janela de Tasks). Eu escuto junto, sem tirar a vez dela
do
  local PG = modules.corelib.ProtocolGame
  local pedacos = ""
  if PG then
    PG.odinTasks = function(texto) -- "O" inteira, "S" comeco, "P" meio, "E" fim: o mesmo formato do client
      local s = texto:sub(1, 1)
      if s == "S" then pedacos = texto:sub(2) return
      elseif s == "P" then pedacos = pedacos .. texto:sub(2) return
      elseif s == "E" then texto = pedacos .. texto:sub(2) pedacos = ""
      elseif s == "O" then texto = texto:sub(2) end
      local ok, j = pcall(json.decode, texto)
      if ok then entender(j) end
    end
    if not PG.odinExtendido then -- so uma vez por client
      PG.odinExtendido = PG.onExtendedOpcode
      PG.onExtendedOpcode = function(self, codigo, texto, ...)
        if codigo == 215 and PG.odinTasks then pcall(PG.odinTasks, texto) end
        return PG.odinExtendido(self, codigo, texto, ...)
      end
    end
  end
end
function Pala.taskPedir()
  local M = modules.game_tasks
  if not M or not M.requestTasks or now - pediu < 4000 then return end
  if M.taskWindow and M.taskWindow:isVisible() then return end -- a janela aberta ja recebe tudo
  pediu, tentou = now, tentou + 1
  pcall(M.requestTasks)
end
schedule(4000, function() Pala.taskPedir() end)
macro(5000, function() if now - pediu > (#L.lista == 0 and (tentou < 4 and 15000 or 120000) or 600000) then Pala.taskPedir() end end)

-- ---------------------------------------------------------------- a nave conta junto: o que falta em cada char
local ARQ = "/bot/" .. modules.game_bot.contentsPanel.config:getCurrentOption().text .. "/nave/task_"
local gravei, gravado = -1e9, ""
macro(5000, function()
  if #L.lista == 0 or now - gravei < 60000 then return end
  local r = {}
  for _, t in ipairs(L.lista) do if not t.done then table.insert(r, { n = t.name, f = falta(t) }) end end
  gravei = now
  local ok, s = pcall(json.encode, { nome = EU, hora = os.time(), t = r })
  if ok and s ~= gravado then gravado = s pcall(function() g_resources.writeFileContents(ARQ .. EU:gsub("[^%w]", "_") .. ".json", s) end) end
end)
local dosOutros, lidoOutros = {}, -1e9
local quemFalta, nOutros = {}, 0 -- nome da task -> { { nome, f } }; quantos chars da nave mandaram a lista
local vistos = {} -- char da nave -> quando apareceu. Quem some por uns segundos continua contando por 5 min (hunts.lua, grupoFirme)
local function outros() -- nome da task -> { quanto falta em cada char da nave }
  if now - lidoOutros < 20000 then return dosOutros end
  lidoOutros, dosOutros, quemFalta, nOutros = now, {}, {}, 0
  local g, nave = Pala.naveGrupo and Pala.naveGrupo(), {}
  for _, s in ipairs(Pala.naveEstados()) do vistos[tostring(s.nome)] = now end
  for _, n in ipairs(type(g) == "table" and g.on and type(g.membros) == "table" and g.membros or {}) do nave[n] = true end
  for n, t in pairs(vistos) do if t < now and (now - t > 300000 or not nave[n]) then vistos[n] = nil end end
  for n in pairs(vistos) do
    local s = { nome = n }
    local arq = ARQ .. tostring(s.nome):gsub("[^%w]", "_") .. ".json"
    local ok, d = pcall(function() return g_resources.fileExists(arq) and json.decode(g_resources.readFileContents(arq)) end)
    if ok and type(d) == "table" and type(d.t) == "table" and os.time() - (tonumber(d.hora) or 0) < 3600 then
      nOutros = nOutros + 1
      for _, x in ipairs(d.t) do
        if x.n and (tonumber(x.f) or 0) > 0 then
          dosOutros[x.n], quemFalta[x.n] = dosOutros[x.n] or {}, quemFalta[x.n] or {}
          table.insert(dosOutros[x.n], tonumber(x.f)) table.insert(quemFalta[x.n], { nome = tostring(s.nome), f = tonumber(x.f) })
        end
      end
    end
  end
  return dosOutros
end

-- ---------------------------------------------------------------- as contas
local function mobsDa(hunt)
  local m = cfg.medidas[hunt]
  if m and type(m.mobs) == "table" then
    local n = 0
    for _, q in pairs(m.mobs) do n = n + q end
    if n >= 60 then return m.mobs, n end
  end
  local t, n = MOBS[hunt], 0
  for _, q in pairs(t or {}) do n = n + q end
  return t, n
end
local function killsPorHora(hunt)
  local m = cfg.medidas[hunt]
  if not m or (m.seg or 0) < 60 or (m.killsH or 0) < 200 then return KILLS[hunt] or 2200 end -- eu ainda nao medi: o que outro char fez
  return m.killsH * math.max(1, math.min(1.5, lvl() / (m.lvl or lvl())))
end
-- { task -> kills por hora que contam } nesta hunt
local function serve(hunt) -- so onde eu ja sei que aguento, ou onde cai 60 levels atras: hoje o level ja permite (Wyrm e Fury ficou esquecida do level 489 ao 600)
  if not Pala.podeHunt(hunt) then return false end
  if Pala.notaHunt(hunt) > 0 then return true end
  local m = cfg.medidas[hunt]
  return m ~= nil and (m.motivo == "MORREU" or m.motivo == "forte demais") and (m.seg or 0) >= 60 and lvl() >= (tonumber(m.lvl) or 9999) + 60
end
local function ritmos(hunt)
  local mobs, total = mobsDa(hunt)
  local r = {}
  if not mobs or total <= 0 then return r end
  local k = killsPorHora(hunt)
  for nome, q in pairs(mobs) do for _, t in ipairs(bichos[nome] or {}) do r[t] = (r[t] or 0) + k * q / total end end
  for t, v in pairs(r) do
    local medido = cfg.taskRitmo[hunt .. "|" .. t.id]
    if medido and (medido.s or 0) >= 180 then r[t] = medido.k elseif v < 60 then r[t] = nil end -- quase nao tem deste bicho
  end
  return r
end
-- hunt -> quantos destes bichos ela da por hora (missao diaria)
function Pala.taskHuntsDe(lista)
  local quero, r = {}, {}
  for _, b in ipairs(lista) do quero[tostring(b):lower()] = true end
  for hunt in pairs(cfg.rotas) do
    local mobs, total = mobsDa(hunt)
    local n = 0
    for nome, q in pairs(mobs or {}) do if quero[nome] then n = n + q end end
    if n > 0 and total > 0 and n / total >= 0.1 then r[hunt] = killsPorHora(hunt) * n / total end
  end
  return r
end
local contas, contasEm = nil, -1e9
local function fazer()
  if contas and not mudou and now - contasEm < 15000 then return contas end
  mudou, contasEm = false, now
  local c = { pts = {}, melhorDa = {}, max = 0 }
  if #L.lista == 0 then contas = c return c end
  c.nunca = {} -- tasks que so tem em hunt que ainda nao medi ou nao aguento
  local topo = 1
  for nome in pairs(cfg.rotas) do if serve(nome) and (cfg.cheias[nome] or 0) < os.time() and not Pala.huntComPk(nome) then topo = math.max(topo, cfg.medidas[nome].goldH or 0) end end
  local naNave = outros()
  local peso = cfg.taskJeito == "meio" and 2 or 0
  for nome in pairs(cfg.rotas) do
    local soma, rapida = 0, nil
    for t, k in pairs(ritmos(nome)) do
      if k > 0 and not cfg.taskPular[t.name] then
        local f = falta(t)
        if f > 0 then
          soma = soma + k / f
          local h = f / k
          rapida = math.min(rapida or h, h)
          local v = c.melhorDa[t]
          if serve(nome) and (not v or h < v.horas) then c.melhorDa[t] = { hunt = nome, horas = h, k = k } end
        end
        for _, x in ipairs(naNave[t.name] or {}) do soma = soma + k / x end -- a kill da nave conta para todos
      end
    end
    local ouro = Pala.notaHunt(nome) > 0 and cfg.medidas[nome].goldH or 0
    if cfg.taskJeito == "gold" and ouro < topo * 0.7 then soma = 0 end -- so hunt que da pelo menos 70% do gold da melhor
    if soma > 0 and (cfg.taskRuim[nome] or 0) < os.time() then
      c.pts[nome] = soma / (1 + peso * math.max(0, 1 - ouro / topo)) -- topo: a que mais da gold e esta livre agora
      if serve(nome) then c.max = math.max(c.max, c.pts[nome]) else c.pts[nome] = nil end
      if rapida and serve(nome) and (cfg.cheias[nome] or 0) < os.time() and not Pala.huntComPk(nome) then c.horas = math.min(c.horas or rapida, rapida) end
    end
  end
  for _, t in ipairs(L.lista) do if falta(t) > 0 and not c.melhorDa[t] and not cfg.taskPular[t.name] then table.insert(c.nunca, t) end end
  contas = c
  return c
end
-- SOZINHO E SO SOBROU TASK DE MAIS DE 8 HORAS (29/12): o Knight foi para a falcon (30 h) e depois para a guzzlemaw (40 h, 26kk de exp/h). A task nao fecha
-- hoje de qualquer jeito: escolhe a hunt por exp e gold, como no modo normal. Apareceu uma mais curta, o modo task volta a mandar
local longa = false
function Pala.taskLonga()
  if not cfg.modoTask or (Pala.grupoTamanho and Pala.grupoTamanho() or Pala.grupoNave and Pala.grupoNave() or 1) > 1 then longa = false return false end
  local h = fazer().horas
  longa = h ~= nil and h > (longa and 5 or 8) -- 30/12: em volta das 8 h ligava e desligava de 10 em 10 min, e a hunt trocava junto
  return longa
end
-- a hunt tem alguma task minha para fazer? (longa tambem conta)
function Pala.taskTem(nome) return cfg.modoTask == true and #L.lista > 0 and (fazer().pts[nome] or 0) > 0 end
-- nota de 0 a 1 para o ranking das hunts; nil = o modo esta desligado ou nao ha mais task para fazer
function Pala.taskNota(nome)
  if not cfg.modoTask or Pala.naveMC() then return end
  local c = fazer()
  if c.max <= 0 or Pala.taskLonga() then return end
  return (c.pts[nome] or 0) / c.max
end
-- quantas tasks desta hunt ainda faltam, somando a nave toda. nil = ainda nao sei; 0 = nao ha mais nada para fazer aqui
function Pala.taskPendentes(hunt)
  if not cfg.modoTask or #L.lista == 0 or not cfg.rotas[hunt or ""] then return end
  if (cfg.taskRuim[hunt] or 0) > os.time() then return 0 end
  local naNave, n = outros(), 0
  for t in pairs(ritmos(hunt)) do
    if not cfg.taskPular[t.name] then n = n + (falta(t) > 0 and 1 or 0) + #(naNave[t.name] or {}) end
  end
  return n
end
-- ACABOU UMA TASK AQUI (minha ou de um da nave): compara todas as hunts de novo na hora. Antes ficava 30 min na hunt fraca, ou ate acabar outra task pequena de la.
-- A conta fica guardada na config: morrer ou recarregar bem na hora em que a task fecha nao perde o aviso
local carregouT = now
macro(2000, function()
  if not cfg.modoTask or not cfg.autoCave or Pala.naveMC() or CaveBot.isOff() or Pala.noTemplo() or now - carregouT < 30000 then return end
  local h = storage._configs.cavebot_configs.selected
  local n = Pala.taskPendentes(h)
  if not n then return end
  local p = cfg.taskPend
  if type(p) == "table" and p.h == h and p.q == nOutros and n < (tonumber(p.n) or 0) or n == 0 and os.time() - (tonumber(cfg.huntLivre) or 0) > 240 and fazer().max > 0 then -- nenhuma em lugar nenhum: fica, nao adianta escolher de novo
    anota("acabou uma task em " .. h .. " (" .. n .. " ainda faltam la, contando a nave): escolho a hunt de novo")
    mudou = true
    Pala.escolherDeNovo()
  end
  if type(p) ~= "table" or p.h ~= h or p.n ~= n or p.q ~= nOutros then cfg.taskPend = { h = h, n = n, q = nOutros } end
end)
-- ficou so task longa: a hunt de agora foi escolhida pela task, entao compara todas de novo, uma vez
macro(5000, function()
  if not cfg.modoTask or not cfg.autoCave or Pala.naveMC() or #L.lista == 0 or now - carregouT < 30000 then return end
  local l = Pala.taskLonga()
  if l and cfg.taskLongaAntes ~= true then
    anota("sozinho e so task de mais de 8 h (a mais rapida: " .. math.floor(fazer().horas) .. " h): escolho a que mais rende entre as que tem task")
    Pala.escolherDeNovo()
  end
  cfg.taskLongaAntes = l
end)
-- acabou de entrar e a lista ainda nao chegou: fica onde esta, no maximo 1 minuto
function Pala.taskEspera() return cfg.modoTask == true and #L.lista == 0 and tentou < 4 and not Pala.naveMC() end
-- quanto este grupo faz questao da hunt da task, em parte do gold da melhor hunt: serve para dividir as hunts com seus outros chars
function Pala.taskPeso() return cfg.taskJeito == "rapida" and 0.5 or cfg.taskJeito == "gold" and 0.1 or 0.25 end
local function atual() return storage._configs.cavebot_configs.selected end
-- a task que esta hunt fecha primeiro
local function taskDaHunt(hunt)
  local m, mh
  for t, k in pairs(ritmos(hunt or "")) do
    if not t.done and not cfg.taskPular[t.name] and k > 0 then local h = falta(t) / k if not mh or h < mh then m, mh = t, h end end
  end
  return m, mh
end
local function huntDeAgora()
  local l = Pala.naveMC() and Pala.naveLider() -- na nave a hunt e a do lider
  if l then return l.cave end
  return Pala.cacando() and atual() or nil
end
function Pala.taskAtual() local h = #L.lista > 0 and huntDeAgora() if h then return taskDaHunt(h) end end
-- para o cartao da sessao: nil = ainda nao sei; sem "total" = aviso
function Pala.taskCartao()
  local h = #L.lista > 0 and huntDeAgora()
  if not h then return end
  local t, horas = taskDaHunt(h)
  if t then return { nome = curta(t), feito = tonumber(t.kills) or 0, total = math.max(1, tonumber(t.required) or 1), horas = horas } end
  local naNave = outros()
  for x in pairs(ritmos(h)) do -- a minha acabou, mas falta para um da nave: mostra a dele, senao parece tempo perdido
    local q = naNave[x.name] and quemFalta[x.name] and quemFalta[x.name][1]
    if x.done and q then local r = math.max(1, tonumber(x.required) or 1) return { nome = curta(x) .. " (" .. q.nome:sub(1, 10) .. ")", feito = math.max(0, r - q.f), total = r } end
  end
  for x in pairs(ritmos(h)) do if x.done then return { nome = curta(x) .. ": pronta", feito = 1 } end end
  return { nome = "esta hunt nao tem" }
end
local function proximas() -- as que da para fazer agora, da mais rapida para a mais demorada
  local c, l = fazer(), {}
  for t, v in pairs(c.melhorDa) do table.insert(l, { t = t, hunt = v.hunt, horas = v.horas }) end
  for _, t in ipairs(L.lista) do -- as puladas ficam no fim, para voce poder voltar atras
    if cfg.taskPular[t.name] and not t.done then table.insert(l, { t = t, pulada = true, horas = 1e9 }) end
  end
  table.sort(l, function(a, b) if a.horas ~= b.horas then return a.horas < b.horas end return tostring(a.t.name) < tostring(b.t.name) end)
  return l
end

-- ---------------------------------------------------------------- aprende o ritmo de verdade e percebe quando a hunt nao conta
local rit = nil
local function somaNave(h) -- quanto falta, somado, para os outros da nave nas tasks desta hunt
  local s, naNave = 0, outros()
  for t in pairs(ritmos(h)) do for _, f in ipairs(naNave[t.name] or {}) do s = s + f end end
  return s
end
macro(1000, function()
  local h = atual()
  if CaveBot.isOff() or isInPz() or Pala.indo() or hppercent() <= 0 or Pala.revidando() or Pala.cacaAtiva() or not cfg.rotas[h] then rit = nil ganhou = {} return end
  if not rit or rit.h ~= h then rit = { h = h, t = now, kills = Pala.kills or 0, semNada = Pala.kills or 0, nave = somaNave(h) } ganhou = {} return end
  local contou = false
  for _ in pairs(ganhou) do contou = true end
  local sn = somaNave(h)
  if sn ~= rit.nave then contou = contou or sn < rit.nave rit.nave = sn end -- contou para um da nave: a hunt serve, mesmo com a minha pronta
  if contou then rit.semNada = Pala.kills or 0 end
  local seg = (now - rit.t) / 1000
  if seg >= 180 then
    for id, n in pairs(ganhou) do
      local ch = h .. "|" .. id
      local v = cfg.taskRitmo[ch] or { k = 0, s = 0 }
      local peso = math.min(v.s, 1800)
      v.k, v.s = (v.k * peso + n / seg * 3600 * seg) / (peso + seg), math.min(3600, v.s + seg)
      cfg.taskRitmo[ch] = v
    end
    rit.t, ganhou, mudou = now, {}, true
  end
  -- 120 bichos e nenhum contou: a task ja estava pronta ou o bicho daqui e outro
  if cfg.modoTask and not Pala.naveMC() and #L.lista > 0 and (fazer().pts[h] or 0) > 0 and (Pala.kills or 0) - rit.semNada >= (rit.nave > 0 and 240 or 120) then
    cfg.taskRuim[h], mudou, rit = os.time() + 10800, true, nil
    anota("120 bichos em " .. h .. " e nenhum contou para task: evito por 3 h")
    Pala.taskPedir()
  end
end)

-- ---------------------------------------------------------------- pontos: so mexe se voce escolher, porque desfazer custa premium points
local PONTO = { { "eu", "EU ESCOLHO" }, { "damage", "DANO" }, { "hp", "VIDA" }, { "mp", "MANA" }, { "exp", "EXP" } }
local usou = -1e9
macro(5000, function()
  local M = modules.game_tasks
  if cfg.taskPonto == "eu" or not L.pontos or L.pontos.tem <= 0 or now - usou < 15000 or not M or not M.allocatePoints then return end
  usou = now
  anota("pondo " .. L.pontos.tem .. " ponto(s) em " .. cfg.taskPonto)
  pcall(M.allocatePoints, cfg.taskPonto, L.pontos.tem)
end)

-- ---------------------------------------------------------------- liga e desliga
local avisouFim = false
-- voce fixou uma hunt com o modo task ligado e a task dela acabou para a nave inteira: o piloto volta a escolher.
-- Antes ficava horas na mesma hunt sem nenhuma task contando
macro(5000, function()
  if not cfg.modoTask or cfg.autoCave or not cfg.afk or Pala.naveMC() or Pala.medindo() or #L.lista == 0 or now - L.em > 900000 or not Pala.cacando() then return end
  local h = atual()
  if not cfg.rotas[h] or taskDaHunt(h) or fazer().max <= 0 or (fazer().pts[h] or 0) > 0 then return end
  local feita
  for t in pairs(ritmos(h)) do if t.done then feita = t end end
  if not feita then return end
  cfg.autoCave = true
  Pala.refresh("autoCave")
  saveConfig()
  anota("acabou a task " .. curta(feita) .. " em " .. h .. ": o piloto volta a escolher a hunt")
  Pala.aviso("Task " .. curta(feita) .. " pronta. Indo para a proxima.", "ok")
end)
function Pala.mudarModoTask(v)
  if v == nil then v = not cfg.modoTask end
  if v and Pala.naveMC() then return Pala.aviso("Na nave quem escolhe a hunt e o lider. Ligue no " .. tostring(Pala.liderNave()) .. ".") end
  if v and #L.lista == 0 then Pala.taskPedir() return Pala.aviso("Ainda nao recebi a lista de tasks do servidor. Espere uns segundos e clique de novo.", "perigo") end
  cfg.modoTask, mudou, avisouFim = v, true, false
  if v and not cfg.autoCave then cfg.autoCave, Pala.autoPorTask = true, now Pala.refresh("autoCave") end -- quem troca de hunt e o piloto
  if v then
    local l = proximas()
    local p = l[1] and not l[1].pulada and l[1]
    Pala.aviso("MODO TASK LIGADO" .. (p and ": " .. curta(p.t) .. " em " .. Pala.nomeDaHunt(p.hunt) or "") .. "." .. (cfg.afk and "" or " Ligue o modo AFK para ele viajar sozinho."), "ok")
  else Pala.aviso("Modo task desligado. Volta a escolher por " .. cfg.focoHunt:upper() .. ".") end
  anota("modo task " .. (v and "LIGADO, jeito " .. cfg.taskJeito or "desligado"))
  saveConfig()
end
macro(5000, function()
  if not cfg.modoTask or Pala.naveMC() or #L.lista == 0 or now - L.em > 900000 then return end
  if fazer().max > 0 then avisouFim = false return end
  if avisouFim then return end
  avisouFim = true
  anota("nenhuma task para fazer no level " .. lvl())
  Pala.aviso("MODO TASK: nao sobrou task para o seu level. Voltei a escolher por " .. cfg.focoHunt:upper() .. ".", "ok")
end)

-- ---------------------------------------------------------------- pagina
Pala.titulo("Modo task", true)
local bModo = Pala.botao("MODO TASK: DESLIGADO", function() Pala.mudarModoTask() end)
bModo:setTooltip("Vai nas hunts que fecham mais rapido as tasks que faltam. Cada task pronta da 1 ponto permanente: vida, mana, dano ou exp")
local resumo = Pala.texto("", "#c4c4ce")
local cartao = setupUI([[
UIWidget
  height: 54
  margin-top: 2
  background-color: #15151a
  border-width: 1
  border-color: #3a3a42

  UIWidget
    id: nome
    anchors.top: parent.top
    anchors.left: parent.left
    anchors.right: parent.right
    margin: 5 6 0 7
    height: 14
    font: verdana-11px-antialised
    text-align: left
    phantom: true
    color: #ffffff
  UIWidget
    id: trilho
    anchors.top: prev.bottom
    anchors.left: parent.left
    anchors.right: parent.right
    margin: 3 7 0 7
    height: 7
    phantom: true
    background-color: #2a2a31
  UIWidget
    id: barra
    anchors.top: trilho.top
    anchors.left: trilho.left
    width: 1
    height: 7
    phantom: true
    background-color: #4fae5b
  UIWidget
    id: quanto
    anchors.top: trilho.bottom
    anchors.left: parent.left
    anchors.right: parent.right
    margin: 3 6 0 7
    height: 14
    font: verdana-11px-antialised
    text-align: left
    phantom: true
    color: #a9a9b5
]])
local function trio(opcoes, chave, aoMudar)
  local ui = setupUI([[
Panel
  height: 25
  margin-top: 2
  layout:
    type: grid
    cell-size: 57 22
    cell-spacing: 2
    num-columns: 3
]])
  local bs = {}
  for _, x in ipairs(opcoes) do
    local b = setupUI("UIWidget\n  font: verdana-11px-antialised\n  text-align: center\n  border-width: 1\n  border-color: #3a3a42\n  background-color: #17171b\n", ui)
    b:setText(x[2]) b:setTooltip(x[3])
    b.onClick = function() cfg[chave] = x[1] for k, w in pairs(bs) do Pala.pintar(w, k == x[1]) end mudou = true saveConfig() if aoMudar then aoMudar() end end
    bs[x[1]] = b
    Pala.pintar(b, cfg[chave] == x[1])
  end
end
trio({ { "rapida", "RAPIDA", "Fecha as tasks o mais rapido possivel, mesmo perdendo gold" }, { "meio", "MEIO", "Equilibra: rapida, mas de preferencia onde tambem cai gold" }, { "gold", "GOLD", "So task em hunt que da pelo menos 70% do gold da melhor" } }, "taskJeito")
local caixa = setupUI([[
Panel
  layout:
    type: verticalBox
    fit-children: true
]])
local linhas = {}
for i = 1, 6 do
  local w = setupUI([[
TyrLinha
  height: 36
  text-align: topLeft
  text-offset: 9 4
  UIWidget
    id: sub
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.bottom: parent.bottom
    margin-left: 9
    margin-bottom: 4
    height: 14
    font: verdana-11px-antialised
    text-align: left
    phantom: true
    color: #e9c46a
]], caixa)
  w.onClick = function()
    if not w.nomeTask then return end
    cfg.taskPular[w.nomeTask] = not cfg.taskPular[w.nomeTask] and true or nil
    mudou = true
    Pala.aviso(cfg.taskPular[w.nomeTask] and "Pulando a task " .. w.nomeTask .. "." or "A task " .. w.nomeTask .. " voltou para a fila.")
    saveConfig()
    Pala.taskPintar()
  end
  linhas[i] = w
end
local bPontos = Pala.botao("PONTOS DE TASK", function()
  local M = modules.game_tasks
  if not M or not M.show then return end
  pcall(M.show) pcall(M.selectTab, "bonus")
end)
bPontos:setTooltip("Abre a janela do jogo onde voce poe os pontos em vida, mana, dano ou exp")
Pala.botao("VER TODAS AS TASKS", function() local M = modules.game_tasks if M and M.show then pcall(M.show) pcall(M.selectTab, "tasks") end end)
local bOnde
bOnde = Pala.botao("PONTO NOVO: EU ESCOLHO", function()
  local i = 1
  for k, x in ipairs(PONTO) do if x[1] == cfg.taskPonto then i = k end end
  cfg.taskPonto = PONTO[i % #PONTO + 1][1]
  usou = now -- 15 s para voce passar pela opcao que nao quer
  saveConfig()
  Pala.taskPintar()
end)
bOnde:setTooltip("Onde por cada ponto que voce ganhar. EU ESCOLHO: o bot nao mexe. Cuidado: tirar os pontos depois custa premium points")

local function milhar(n) local s = tostring(math.floor(n)):reverse():gsub("(%d%d%d)", "%1."):reverse() return (s:gsub("^%.", "")) end
local function tempo(h) if h >= 100 then return "+100 h" elseif h >= 10 then return math.floor(h + 0.5) .. " h" elseif h >= 1 then return math.floor(h) .. "h" .. string.format("%02d", math.floor((h % 1) * 60)) end return math.max(1, math.floor(h * 60 + 0.5)) .. " min" end
Pala.taskTempo = tempo
local function por(w, t) if w:getText() ~= t then w:setText(t) end end
function Pala.taskPintar()
  por(bModo, cfg.modoTask and "MODO TASK: LIGADO" or "MODO TASK: DESLIGADO")
  bModo:setColor(cfg.modoTask and "#9df0ae" or Pala.cor("#e9d7a6"))
  local onde = "EU ESCOLHO"
  for _, x in ipairs(PONTO) do if x[1] == cfg.taskPonto then onde = x[2] end end
  por(bOnde, "PONTO NOVO: " .. onde)
  if #L.lista == 0 then
    por(resumo, tentou >= 4 and "O client nao mandou\na lista de tasks" or "Buscando as tasks...")
    por(cartao.nome, "--") por(cartao.quanto, "") cartao.barra:setWidth(1)
    for _, w in ipairs(linhas) do w.nomeTask = nil por(w, "") por(w.sub, "") w:setVisible(false) end
    return
  end
  local feitas = tonumber(L.resumo and L.resumo.completed) or 0
  local b = L.pontos and L.pontos.bonus or {}
  por(resumo, feitas .. " de " .. (tonumber(L.resumo and L.resumo.total) or #L.lista) .. " prontas\nHP +" .. (b.hp or 0) .. "  MP +" .. (b.mp or 0) .. "\nDano +" .. (b.damage or 0) .. "  Exp +" .. (b.exp or 0))
  resumo:setTooltip(#fazer().nunca .. " tasks ficam para depois: a hunt delas ainda e forte demais, nao foi testada ou nao tem caminho")
  local tem = L.pontos and L.pontos.tem or 0
  por(bPontos, tem > 0 and "USAR " .. tem .. (tem > 1 and " PONTOS" or " PONTO") or "PONTOS DE TASK")
  bPontos:setColor(tem > 0 and "#9df0ae" or Pala.cor("#e9d7a6"))
  local t, h = Pala.taskAtual()
  local l = proximas()
  if not t and l[1] and not l[1].pulada then t, h = l[1].t, l[1].horas end
  if t then
    local tem2, total = tonumber(t.kills) or 0, math.max(1, tonumber(t.required) or 1)
    por(cartao.nome, curta(t))
    por(cartao.quanto, milhar(tem2) .. "/" .. milhar(total) .. (h and "  " .. tempo(h) or ""))
    cartao.barra:setWidth(math.max(1, math.floor((cartao.trilho:getWidth()) * math.min(1, tem2 / total))))
  else por(cartao.nome, "Nenhuma no seu level") por(cartao.quanto, "") cartao.barra:setWidth(1) end
  for i, w in ipairs(linhas) do
    local x = l[i]
    w:setVisible(x ~= nil)
    w.nomeTask = x and x.t.name or nil
    por(w, x and curta(x.t) or "")
    if x then w:setTooltip(table.concat(type(x.t.monsters) == "table" and x.t.monsters or {}, ", ") .. "\nClique para pular esta task, ou para voltar a fazer") end
    por(w.sub, not x and "" or x.pulada and "PULADA, clique p/ voltar" or tempo(x.horas) .. "  " .. Pala.nomeDaHunt(x.hunt))
    w.sub:setColor(x and x.pulada and "#6d6d76" or "#e9c46a")
    w:setColor(x and x.pulada and "#6d6d76" or "#ffffff")
  end
end
macro(2000, function() Pala.taskPintar() end)
-- para testes de fora: o que ele sabe e o que escolheria, sem ligar nada
function Pala.taskRelatorio()
  anota("LISTA: " .. #L.lista .. " tasks, prontas " .. tostring(L.resumo and L.resumo.completed) .. ", " .. (L.resumo and L.resumo.vip and "VIP" or "FREE") .. ", pontos " .. tostring(L.pontos and L.pontos.tem) .. " de " .. tostring(L.pontos and L.pontos.ganhos))
  for _, t in ipairs(L.lista) do anota("  " .. tostring(t.name) .. " " .. tostring(t.kills) .. "/" .. tostring(t.required) .. (t.done and " PRONTA" or "") .. " [" .. table.concat(type(t.monsters) == "table" and t.monsters or {}, ", ") .. "] " .. tostring(t.reward or "")) end
  local antes = cfg.taskJeito
  for _, j in ipairs({ "rapida", "meio", "gold" }) do
    cfg.taskJeito, mudou = j, true
    local c, l = fazer(), {}
    for nome, p in pairs(c.pts) do table.insert(l, { nome, p }) end
    table.sort(l, function(a, b) return a[2] > b[2] end)
    local s = {}
    for i = 1, math.min(6, #l) do s[i] = l[i][1] .. " " .. string.format("%.2f", l[i][2] / math.max(c.max, 1e-9)) end
    anota("jeito " .. j .. ": " .. table.concat(s, ", "))
  end
  cfg.taskJeito, mudou = antes, true
  for i, x in ipairs(proximas()) do if i <= 12 then anota("  fila " .. i .. ": " .. tostring(x.t.name) .. " " .. (x.pulada and "pulada" or string.format("%.2f h em %s", x.horas, x.hunt))) end end
end
