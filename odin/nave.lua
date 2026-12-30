-- NAVE: varios chars seus jogando como um so (o "mage bomb" / navigation do ElfBot e do MageBot).
-- Os clients conversam por arquivos na pasta nave/, sem servidor de fora: tudo fica neste computador.
-- Regras do Primot: no PvP no maximo 3 MCs (13); MC nao entra em area de Castle (14) nem em evento (16).
local D = configDir .. "/nave"
if not g_resources.directoryExists(D) then g_resources.makeDir(D) end
local EU = player:getName()
local MAX_MC_PVP = 3
for k, v in pairs({ naveAceita = true, naveDist = 1, naveEspera = true, naveEsperaDist = 8, naveQtdSegue = 20, naveQtdMonstro = 20, naveQtdPlayer = 3, naveMonstros = true,
  naveFila = true, naveArea = true, naveForcar = true, naveForcarHp = 80, naveParty = true, naveVolta = true, teclaNaveFollow = "", teclaNaveAtaque = "", teclaNaveCombo = "", teclaNaveLogar = "", teclaNaveSair = "", teclaNaveLigar = "" }) do
  if cfg[k] == nil then cfg[k] = v end
end
if not cfg.naveFilaV1 then cfg.naveFilaV1, cfg.naveFila = true, true end -- vale a opcao do lider: ligada em todos, a fila nao depende de qual char lidera

if cfg.naveVersao ~= 4 then cfg.naveVersao, cfg.naveArea, cfg.naveForcarHp = 4, true, 80 end -- agora testa sozinho antes de liberar
if type(cfg.naveEscolha) ~= "table" then cfg.naveEscolha = {} end -- nome -> false: fica de fora da nave deste lider

-- ---------------------------------------------------------------- arquivos
local lidos = {}
local function ler(nome)
  local r, rv = Pala.redeLer(nome) -- char de outro PC, ou o grupo montado na aba PARTY
  if r ~= nil then return r or nil, rv end
  local antes = lidos[nome]
  if antes and antes.em and now - antes.em < 40 and now >= antes.em then return antes.valor, antes.visto or -1e9 end -- ja li neste instante
  local arq = D .. "/" .. nome .. ".json"
  local ok, texto = pcall(function() return g_resources.fileExists(arq) and g_resources.readFileContents(arq) end)
  local c = lidos[nome] or {}
  c.em = now
  lidos[nome] = c
  if ok and texto and texto ~= c.texto then
    local bom, t = pcall(json.decode, texto)
    if bom and type(t) == "table" then -- o primeiro conteudo pode ser de ontem: so conta como vivo quando mudar
      c.visto = c.texto and now or -1e9
      c.texto, c.valor = texto, t
    end -- lido pela metade: fica o anterior
  end
  return c.valor, c.visto or -1e9
end
local function escrever(nome, t)
  if Pala.redeEscrever(nome, t) then return end
  local ok, s = pcall(json.encode, t)
  if ok then g_resources.writeFileContents(D .. "/" .. nome .. ".json", s) end
end
local function arqDe(nome) return "char_" .. nome:gsub("[^%w]", "_") end
local function vivo(nome) -- estado de um char, se ele escreveu nos ultimos 3s
  local s, visto = ler(arqDe(nome))
  return s and now - visto < 3000 and s or nil
end
local function perto(a, b) return a.z == b.z and getDistanceBetween(a, b) or 999 end
local function copia(p) return { x = p.x, y = p.y, z = p.z } end

-- DUAS NAVES (arquivo nave/divisao.json: { on, id, de = { nome = 1 ou 2 }, lider = { nome da 1, nome da 2 }, reforco }).
-- Cada nave tem o proprio arquivo de grupo. A mudanca so vale no templo, para ninguem ficar sozinho no meio da hunt.
-- Socorro (reforco.lua): enquanto a briga dura, quem veio ajudar le o grupo da nave atacada e todos lutam como um time so
if cfg.naveN ~= 2 then cfg.naveN = 1 end
local function divisao() local d = ler("divisao") return type(d) == "table" and d or nil end
local function pendente() local d = divisao() return d ~= nil and d.id ~= cfg.naveDivId end
-- CADA UM NA SUA (arquivo nave/solo.json: { on, id }): nenhuma nave. Cada char caca sozinho a propria missao ou task, e no PvP todos vao (socorro.lua)
local function solo() if Pala.questAtiva() then return nil end local s = ler("solo") return type(s) == "table" and s.on == true and s or nil end
function Pala.naveSolo() return solo() ~= nil end
local function dividida() if solo() then return nil end local d = divisao() return d ~= nil and d.on == true and not pendente() and (not d.rede or d.lider[2] ~= "") and d or nil end
local function juncao() local r = Pala.reforcoAtual() return r and r.para and r.fase == "chegou" and r or nil end
local function veio(nome) local r = juncao() return r ~= nil and table.contains(r.vem or {}, nome) end
local function minhaNave() local r = juncao() return r and table.contains(r.vem or {}, EU) and r.para or cfg.naveN end
local function arqGrupo(x) return (x or minhaNave()) == 2 and "grupo2" or "grupo" end
local function lerGrupo(arq) local s = solo() if s then return { on = false, id = "solo" .. tostring(s.id) } end return ler(arq) end
local G = lerGrupo(arqGrupo(cfg.naveN)) or { on = false }
local function souLider() return G.on and G.lider == EU end
local function convidado() return veio(EU) or (cfg.naveAceita or Pala.questAtiva() ~= nil) and (pendente() and table.contains(G.membros or {}, EU) or not G.so or table.contains(G.so, EU)) end
-- os MCs da nave e, numa briga com socorro, tambem quem veio ajudar
local function membros()
  local r = juncao()
  if not r then return G.membros or {} end
  local l = {}
  for _, lista in ipairs({ G.membros or {}, r.vem or {} }) do
    for _, nome in ipairs(lista) do if nome ~= G.lider and not Pala.reforcoSai(nome) and not table.contains(l, nome) then table.insert(l, nome) end end
  end
  return l
end
function Pala.naveNumero() return dividida() and cfg.naveN or nil end
function Pala.outraNave() return dividida() and (ler(arqGrupo(3 - cfg.naveN)) or { on = false }) or nil end
function Pala.naveReforco(v) -- le ou muda o botao REFORCO, que vale para as duas naves
  local d = dividida()
  if v == nil then if d then return d.reforco == true end return G.reforco == true end
  if d then d.reforco = v == true escrever("divisao", d) end
end
function Pala.naveMC() return G.on and G.lider ~= EU and convidado() end
function Pala.naveOn() return G.on and (souLider() or convidado()) end
-- char SEU, deste computador, esteja ou nao na nave: nunca e inimigo, nunca vira alvo
local meus = {}
function Pala.meuChar(nome) return type(nome) == "string" and (nome == EU or meus[nome:lower()] == true) end
function Pala.daNave(nome)
  if Pala.meuChar(nome) then return true end
  if not G.on then return false end
  return nome == G.lider or table.contains(G.membros or {}, nome)
end
local function ajustes()
  return { dist = cfg.naveDist, monstros = cfg.naveMonstros, fila = cfg.naveFila,
    qSegue = cfg.naveQtdSegue, qMonstro = cfg.naveQtdMonstro, qPlayer = math.min(cfg.naveQtdPlayer, MAX_MC_PVP) }
end
-- usados pelo reforco (reforco.lua)
function Pala.naveGrupo() return G end
function Pala.naveVivo(nome) return vivo(nome) end
local function minhaPosicao() -- 1 = primeiro MC da nave
  local i = 0 -- char de outro PC nao ocupa vaga: cada computador conta os seus
  for _, nome in ipairs(membros()) do if nome == EU then return i + 1 elseif not G.rede or Pala.meuChar(nome) then i = i + 1 end end
  return 999
end
local function mudarGrupo(campos)
  if solo() then return end
  local arq = arqGrupo()
  G = ler(arq) or G
  for k, v in pairs(campos) do G[k] = v end
  G.id = os.time() .. "_" .. math.random(1, 9999)
  escrever(arq, G)
end

-- chars deste computador: cada client avisa que existe, com a nave ligada ou nao. Sem limite de quantidade.
local function online(nome)
  local s, visto = ler("on_" .. nome:gsub("[^%w]", "_"))
  return s and now - visto < 7000 and s or nil
end
-- para dividir as hunts: um char que travou ou recarregou por uns segundos nao perdeu a hunt dele
local function presente(nome)
  local s, visto = ler("on_" .. nome:gsub("[^%w]", "_"))
  return s and now - visto < 90000 and s or nil
end
local conhecidos = {}
local function procurarChars()
  local l = {}
  for _, f in ipairs(g_resources.listDirectoryFiles(D, false, false)) do
    local arq = f:match("^(on_.+)%.json$")
    local s = arq and ler(arq)
    if s and s.nome and s.nome ~= EU then table.insert(l, s) meus[s.nome:lower()] = true end -- fica marcado mesmo se deslogar
  end
  table.sort(l, function(a, b) return a.nome < b.nome end)
  conhecidos = l
end
if cfg.naveSoShare == nil then cfg.naveSoShare = true end
-- a exp so divide se o menor tiver pelo menos 2/3 do level do maior. Quem estraga isso fica de fora ate o level encaixar
local foraDoShare = {}
local function escolhidos()
  if G.rede then return G.so or {} end
  if pendente() and G.lider == EU then return G.so or {} end -- a troca so vale no templo: ate la ninguem sai da nave
  local cand, l = {}, {}
  foraDoShare = {}
  local d = dividida()
  for _, s in ipairs(conhecidos) do if cfg.naveEscolha[s.nome] ~= false and (not d or (tonumber((d.de or {})[s.nome]) or 1) == cfg.naveN) then table.insert(cand, { nome = s.nome, lvl = tonumber(s.lvl) }) end end
  if cfg.naveSoShare and not d then -- entra primeiro quem esta mais perto do level do lider
    local meu = lvl()
    local ordem, min, max = {}, meu, meu
    for _, c in ipairs(cand) do table.insert(ordem, c) end
    local function longe(c) return c.lvl and math.max(c.lvl / meu, meu / c.lvl) or 1 end
    table.sort(ordem, function(a, b) local x, y = longe(a), longe(b) if x ~= y then return x < y end return a.nome < b.nome end)
    for _, c in ipairs(ordem) do
      if c.lvl then
        local a, b = math.min(min, c.lvl), math.max(max, c.lvl)
        if a < math.ceil(b * 2 / 3) then foraDoShare[c.nome] = true else min, max = a, b end
      end
    end
  end
  for _, c in ipairs(cand) do if not foraDoShare[c.nome] then table.insert(l, c.nome) end end
  return l
end
-- hunt em que outro char seu ja caca por conta propria: dois grupos seus na mesma cave se atrapalham e a area de um acerta o outro
local minhaHunt, huntDesde = nil, 0
local function huntAgora()
  if Pala.medindo and Pala.medindo() and minhaHunt then return minhaHunt, huntDesde end -- saiu so para testar outra: volta em 5 min
  if Pala.naveMC() or not CaveBot or not (CaveBot.isOn() or Pala.indo and Pala.indo()) then minhaHunt = nil return end
  local h = storage._configs.cavebot_configs.selected
  if h ~= minhaHunt then minhaHunt, huntDesde = h, os.time() end
  return minhaHunt, huntDesde
end
function Pala.huntDeOutroMeu(hunt)
  for _, c in ipairs(conhecidos) do
    local s = presente(c.nome)
    local meuQ, minhaPerda = Pala.quererHunt()
    local disputa = s and meuQ == hunt and s.quer == hunt and not (souLider() and table.contains(G.membros or {}, s.nome) and not s.fora)
    if disputa and (tonumber(s.perda) or 0) > minhaPerda * 1.3 then return s.nome end -- ele perde bem mais sem ela: e dele
    if disputa and minhaPerda > (tonumber(s.perda) or 0) * 1.3 then -- eu perco mais: e minha, ele sai sozinho
    elseif s and s.hunt == hunt and not (souLider() and table.contains(G.membros or {}, s.nome) and not s.fora) then
      if minhaHunt ~= hunt then return s.nome end
      local dele = tonumber(s.huntDesde) or 0
      if dele < huntDesde or dele == huntDesde and s.nome < EU then return s.nome end -- quem chegou primeiro fica
    end
  end
end
local presenca = 0
local function avisarPresenca()
  presenca = presenca + 1
  local quer, perda = Pala.quererHunt()
  local hunt, desde = huntAgora()
  escrever("on_" .. EU:gsub("[^%w]", "_"), { -- "parou": PARAR TUDO ha pouco. "saiu": voce tirou, ou caca sozinho
    aqui = Pala.huntAqui and Pala.huntAqui() or nil, fora = not cfg.naveAceita and (cfg.naveParouEm and os.time() - cfg.naveParouEm < 900 and "parou" or "saiu") or nil, nome = EU, voc = cfg.voc, lvl = lvl(), n = presenca, hunt = hunt, quer = quer, perda = perda, huntDesde = hunt and desde or nil, banco = Pala.bancoEstado and Pala.bancoEstado() or nil })
end
Pala.avisarPresenca = avisarPresenca
function Pala.naveMudar(campos) mudarGrupo(campos) end
function Pala.naveMeus() return conhecidos end
function Pala.naveOnline(nome) return online(nome) ~= nil end
function Pala.naveHunt(nome) local s, o = vivo(nome), online(nome) return s and s.cave or o and (o.hunt or o.aqui) or nil end
function Pala.meusChars() local l = {} for _, c in ipairs(conhecidos) do local s = online(c.nome) if s then table.insert(l, s) end end return l end -- os outros chars deste computador, ligados agora
avisarPresenca()
macro(2000, avisarPresenca)
macro(1000, procurarChars)
procurarChars()

-- ---------------------------------------------------------------- magia de area com os seus chars por perto
-- comeca testando com uma magia fraca. Se QUALQUER char seu perder vida ou mana por causa de outro, todos param de acertar aliados.
local area = ler("area") or {}
local testes, ultimoTeste = 0, -1e9
macro(500, function()
  local nova = ler("area") or area
  if nova.modo ~= area.modo then Pala.areaMudou, testes = now, 0 end
  area = nova
end)
function Pala.liderLoot() -- MC: a hunt e a lista de itens que o lider decidiu
  if not Pala.naveMC() then return end
  local L = vivo(G.lider)
  return L and L.loot
end
function Pala.liderNave() return G.on and G.lider or nil end
function Pala.lvlAliado(nome)
  local s = online(nome) or vivo(nome)
  return s and s.lvl
end
-- vida de verdade: no mago a mana conta, porque o utamo gasta ela primeiro. Tem que sobrar para 3 golpes meus dos mais fortes
local golpeEm = {}
function Pala.aguenta(nome)
  local s = vivo(nome)
  if not s or not s.folego then return true end
  local g = golpeEm[nome:lower()]
  return s.folego >= 3 * (g and now - g.t < 300000 and g.v or 350)
end
onTextMessage(function(_, text)
  local quem, v = text:lower():match("^(.-) loses (%d+) %a+ due to your attack")
  if not quem or not Pala.daNave or quem:find("^an? ") then return end
  local g, valor = golpeEm[quem], tonumber(v)
  if not g or now - g.t > 300000 or valor > g.v then golpeEm[quem] = { v = valor, t = now } end
end)
-- so para o lider: quantos chars ativos, o menor level e se tem druid curando
function Pala.grupoNave()
  if not souLider() then return 1, lvl(), false end
  local n, menor, druid = 1, lvl(), cfg.voc == "ED"
  for _, nome in ipairs(G.membros or {}) do
    local s = vivo(nome)
    if s and s.lvl then
      n, menor = n + 1, math.min(menor, s.lvl)
      druid = druid or s.voc == "ED"
    end
  end
  return n, menor, druid
end
-- lider: segura o !templo ate todo mundo da nave poder ir junto (na PZ ou fora de luta), no maximo 30s
local esperaDesde, esperaVista = nil, 0
function Pala.naveEsperar()
  if not souLider() or not G.follow then return false end
  if now - esperaVista > 6000 then esperaDesde = nil end
  esperaVista = now
  local quem
  for _, nome in ipairs(G.membros or {}) do
    local s = vivo(nome)
    if s and not s.pz and s.luta and s.hp > 0 and perto(pos(), s.pos) <= 60 then quem = nome break end
  end
  if not quem then esperaDesde = nil return false end
  if not esperaDesde then
    esperaDesde = now
    Pala.aviso("Esperando " .. quem .. " entrar na PZ para usar o !templo.")
  end
  return now - esperaDesde < (Pala.cacaAtiva() and 8000 or 30000) -- em socorro quem ficou para tras vem de !templo logo depois
end
function Pala.areaNave()
  if not cfg.naveArea or now - (Pala.areaMudou or -1e9) < 4000 then return "fere" end
  return area.estado or "testar"
end
-- segunda chance: com o modo seguro do PvP ligado (e a pomba branca, se o client tiver) a area pode poupar quem nao e inimigo
local function modoSeguro()
  if Pala.maoFechada() then return false end
  if g_game.isSafeFight() then return false end
  g_game.setSafeFight(true)
  return true
end
macro(3000, function()
  local t = g_game.getAttackingCreature()
  local meuPerto = false -- char seu fora da minha party na tela: modo seguro sempre ligado
  for _, c in ipairs(getSpectators(false)) do
    if c:isPlayer() and not c:isLocalPlayer() and not c:isPartyMember() and Pala.meuChar(c:getName()) then meuPerto = true break end
  end
  if (meuPerto or area.modo == "seguro" and Pala.naveOn()) and not (t and t:isPlayer()) and not Pala.maoFechada() then
    modoSeguro()
    pcall(function() if g_game.getFeature(50) and g_game.getPVPMode() ~= 0 then g_game.setPVPMode(0) end end)
  end
end)
-- ja machucava antes desta versao: vale a segunda chance uma vez
if area.estado == "fere" and not area.modo then area, Pala.areaMudou = { modo = "seguro" }, now escrever("area", area) end
local ultimaNota = -1e9
local function areaFere(quem, texto)
  if cfg.naveForcar then -- liberado por voce: so anota quanto machuca, no maximo 1 vez por minuto
    if now - ultimaNota > 60000 then ultimaNota = now Pala.arquivo("piloto.txt", "area na nave: " .. tostring(texto)) end
    return
  end
  if area.estado == "fere" then return end
  Pala.arquivo("piloto.txt", "area: " .. tostring(texto) .. " | modo seguro " .. tostring(g_game.isSafeFight()) .. " | " .. tostring(area.modo))
  if area.modo ~= "seguro" then
    area, testes, ultimoTeste = { modo = "seguro" }, 0, now
    Pala.areaMudou = now
    escrever("area", area)
    return Pala.aviso("Area acertou um char seu. Testando com o modo seguro do PvP ligado.")
  end
  if now - (Pala.areaMudou or -1e9) < 4000 then return end -- ainda era o golpe de antes de ligar o modo seguro
  area = { estado = "fere", modo = "seguro", quem = quem, texto = texto, hora = os.date("%d/%m %H:%M") }
  escrever("area", area)
  Pala.arquivo("piloto.txt", "magia de area machucou um aliado: " .. quem)
  Pala.aviso("Area machuca os seus chars: agora so solto sem ninguem da nave dentro.", "perigo")
end
function Pala.areaPassou()
  if area.estado then return end
  ultimoTeste = now
  local t = now
  schedule(900, function()
    if area.estado or ultimoTeste ~= t then return end
    testes = testes + 1
    if testes >= 3 then
      area = { estado = "ok", modo = area.modo, hora = os.date("%d/%m %H:%M") }
      escrever("area", area)
      Pala.aviso("Area liberada: nao machuca os seus chars.", "ok")
    end
  end)
end
onTextMessage(function(_, text)
  local t = text:lower()
  local quem = t:match("^you lose %d+ %a+ due to an attack by (.-)%.?$") or t:match("^(.-) loses %d+ %a+ due to your attack")
  if not quem or quem:find("^an? ") then return end
  local nomes = { G.lider or "" }
  for _, nome in ipairs(G.membros or {}) do table.insert(nomes, nome) end
  for _, nome in ipairs(nomes) do if nome ~= "" and nome ~= EU and nome:lower() == quem then return areaFere(nome, text) end end
end)

local ordemVista = (ler("ordem") or {}).id
local function mandar(acao, extra)
  local o = extra or {}
  o.acao, o.id, o.hora, o.de, o.nave = acao, os.time() .. "_" .. math.random(1, 99999), os.time(), EU, cfg.naveN
  escrever("ordem", o)
end

-- ---------------------------------------------------------------- por onde eu passei (escada, buraco, portal, corda...)
local trans, n = {}, os.time() - 1798000000 -- cresce sempre, mesmo se o client reiniciar: os MCs guardam ate onde ja seguiram
do -- recarregou no mesmo lugar: nao perde o historico
  local s = ler(arqDe(EU))
  if s and s.pos and type(s.trans) == "table" and #s.trans > 0 and perto(s.pos, pos()) <= 2 then
    trans, n = s.trans, math.max(n, s.trans[#s.trans].n or 0)
  end
end
local usou, falou
onUse(function(p, id)
  if p.x ~= 0xFFFF and now - (Pala.usoDoBugmap or -1000) > 200 then usou = { t = now, pos = copia(p), id = id } end
end)
-- so ferramenta usada no chao: potion e runa em alguem nao sao passagem (levavam os MCs para o quadrado errado)
local FERRAMENTA = { [646] = true, [3003] = true, [3456] = true, [3457] = true, [3308] = true, [5710] = true, [9594] = true, [9596] = true, [9598] = true }
onUseWith(function(_, id, alvo)
  if not FERRAMENTA[id] then return end
  local ok, p = pcall(function() return not alvo:isCreature() and alvo:getPosition() end)
  if ok and p and p.x ~= 0xFFFF then usou = { t = now, pos = copia(p), id = id, com = true } end
end)
-- o servidor nao devolve os comandos "!" no chat: anota na hora de mandar (do bot ou digitado). So guarda comando de ir a algum lugar.
local function anotarFala(texto)
  if type(texto) ~= "string" then return end
  local t = texto:lower()
  if t:find("^!bless") then Pala.disseBless = now end
  if (t:find("^!") or t:find("^exani")) and not t:find("sellall") and not t:find("bless") and not t:find("depositall") and not t:find("task") and not t:find("autoloot") and not t:find("balance") then
    falou = { t = now, texto = texto }
  end
end
g_game.odinFalou = anotarFala
if not g_game.odinTalk then -- so uma vez por client: embrulhar duas vezes vira laco sem fim
  g_game.odinTalk, g_game.odinTalkChannel = g_game.talk, g_game.talkChannel
  g_game.talk = function(texto, ...)
    pcall(g_game.odinFalou, texto)
    return g_game.odinTalk(texto, ...)
  end
  g_game.talkChannel = function(modo, canal, texto, ...)
    pcall(g_game.odinFalou, texto)
    return g_game.odinTalkChannel(modo, canal, texto, ...)
  end
end
local sayAntes, doBot = say, false
say = function(texto, ...)
  anotarFala(texto)
  doBot = true
  local ok = pcall(sayAntes, texto, ...)
  doBot = false
  return ok
end
-- voce digitou !templo (ou usou a hotkey do client): o CaveBot nao te leva embora de novo
local falouAntes = g_game.odinFalou
g_game.odinFalou = function(texto)
  falouAntes(texto)
  if not doBot and type(texto) == "string" and texto:lower():find("^!templo") and Pala.cacando() then Pala.pararCave("voce usou !templo") end
end

local pzAntes = false
macro(100, function() pzAntes = isInPz() end)
onPlayerPositionChange(function(novo, velho)
  if not novo or not velho or (novo.z == velho.z and getDistanceBetween(novo, velho) <= 1) then return end
  n = n + 1
  local esta = n
  schedule(350, function() -- cheguei numa area protegida?
    for _, t in ipairs(trans) do if t.n == esta then t.pzPara = isInPz() and posz() == t.para.z Pala.redePassei(t) end end
  end)
  table.insert(trans, { n = n, de = copia(velho), para = copia(novo), dir = player:getDirection(),
    uso = usou and now - usou.t < 2500 and usou.pos.z == velho.z and getDistanceBetween(usou.pos, velho) <= 1 and { pos = usou.pos, id = usou.id, com = usou.com } or nil,
    fala = falou and now - falou.t < 6000 and falou.texto or nil, pz = pzAntes or nil })
  if #trans > 15 then table.remove(trans, 1) end
  local t = trans[#trans]
  if not t.uso and not t.fala and hppercent() > 0 then Pala.aprenderPortal(t.de, t.para) end -- passos.lua: nao pisa la sem querer de novo
  usou, falou = nil, nil
end)

-- ---------------------------------------------------------------- estado deste char para os outros
local seq, ultimoTexto, publicado = 0, nil, 0
local PASSO = { [0] = { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 }, { 1, -1 }, { 1, 1 }, { -1, 1 }, { -1, -1 } }
local vaga -- lider: quadrados por onde eu preciso passar e tem MC meu em cima
local situacao = ""
function Pala.naveSit() return situacao end
-- rastro do lider: um ponto a cada 8 sqm. O MC que ficou longe segue por aqui, em vez de o lider parar para esperar
local rastro, rastroN = {}, 0
macro(150, function()
  if not souLider() then rastro = {} return end
  local p, u = pos(), rastro[#rastro]
  if u and u.z == p.z and math.max(math.abs(u.x - p.x), math.abs(u.y - p.y)) < 8 then return end
  rastroN = rastroN + 1
  table.insert(rastro, { x = p.x, y = p.y, z = p.z, n = rastroN })
  if #rastro > 18 then table.remove(rastro, 1) end
end)
local function publicar()
  seq, publicado = seq + 1, now
  local t = Pala.alvoMarcado() or g_game.getAttackingCreature()
  local p = pos()
  escrever(arqDe(EU), { ret = Pala.reforcoSai(EU) or nil, vaga = vaga and vaga.q or nil, mudo = Pala.caladoPeloServidor() or nil, seq = seq, nome = EU, pos = copia(p), hp = hppercent(), mp = manapercent(), lvl = lvl(), voc = cfg.voc, pz = isInPz(), luta = isInFight(), volta = Pala.voltando() or nil, am = cfg.amigos or nil, semBless = Pala.semBless, bl = Pala.blessEstado(), loot = souLider() and cfg.lootHunt and { hunt = cfg.lootHunt, itens = cfg.lootLista or {} } or nil, folego = hp() + (Pala.voc().mago and hasManaShield() and mana() or 0), mortes = Pala.naveMortes, lim = Pala.limiteLista(), mb = Pala.morteBicho(), boss = Pala.bossEstado(),
    ras = souLider() and rastro or nil, vai = souLider() and cfg.huntJeito == "correndo" and CaveBot.isOn() and Pala.destinoPasso() or nil, gs = math.floor(Pala.goldSessao()), alvo = t and { id = t:getId(), nome = t:getName(), player = t:isPlayer() } or nil, trans = trans, sit = situacao, portas = Pala.portasEstado(), rec = Pala.recompensaFalta(), soc = Pala.socorroEstado(), cof = Pala.cofreEstado(), rv = cfg.revide or nil, pvp = Pala.pvpAtivo(), ab = Pala.abriPk(), pk = Pala.meuPk and Pala.meuPk() or nil, foco = Pala.focoPk and Pala.focoPk() or nil, pkV = Pala.pkVisto and Pala.pkVisto() or nil, escudo = player:getShield(), fuga = Pala.alvoFugindo() or nil, cz = cfg.cercoPvp or nil, caca = Pala.cacaEstado(), lt = Pala.lutaEstado and Pala.lutaEstado() or nil, stam = (Pala.staminaFalhou or -1) < now and stamina() or nil, stp = Pala.staminaEstoque and Pala.staminaEstoque() or nil, stlim = Pala.staminaLimite and Pala.staminaLimite() or nil, naoPk = Pala.naoPk and Pala.naoPk() or nil, cerco = Pala.cercoEstado and Pala.cercoEstado() or nil,
    cave = CaveBot.isOn() and storage._configs.cavebot_configs.selected or nil })
end
-- gold que a nave INTEIRA ganhou: cada corpo cai para quem bateu mais, entao o gold so do lider engana na hora de escolher a hunt
local ganhoMcs, vistoMc = 0, {}
macro(1000, function()
  if not souLider() then return end
  for _, nome in ipairs(G.membros or {}) do
    local s = vivo(nome)
    local g = s and tonumber(s.gs)
    if g then
      local v = vistoMc[nome]
      if v then ganhoMcs = ganhoMcs + (g >= v and g - v or g) end -- diminuiu: o client dele recarregou e recomecou do zero
      vistoMc[nome] = g
    end
  end
end)
function Pala.goldNave() return Pala.goldSessao() + ganhoMcs end
-- BECO: fora da PZ ninguem atravessa ninguem. O lider entra num corredor de 1 sqm sem saida, os MCs entram atras e fecham a volta:
-- ele ficava preso por eles ate o !templo. Parado 0,7 s com um MC no caminho: publica o caminho e quem estiver nele sai para o lado
local vagaPos, vagaDesde = nil, 0
macro(200, function()
  if not souLider() or isInPz() or Pala.revidando() or hppercent() <= 0 then if vaga then vaga = nil publicar() end vagaPos = nil return end
  local p, q = pos(), Pala.querIr
  if not vagaPos or p.x ~= vagaPos.x or p.y ~= vagaPos.y or p.z ~= vagaPos.z then vagaPos, vagaDesde = copia(p), now end
  if vaga and (now > vaga.ate or p.z ~= vaga.z) then vaga = nil publicar() end
  if vaga and now - vagaDesde < 1500 or now - vagaDesde < 700 or not q or now - q.t > 1500 or q.z ~= p.z then return end
  local aqui, tem = {}, false
  for _, nome in ipairs(G.membros or {}) do
    local s = vivo(nome)
    if s and s.pos.z == p.z and math.max(math.abs(s.pos.x - p.x), math.abs(s.pos.y - p.y)) <= 4 then aqui[s.pos.x .. "," .. s.pos.y], tem = true, true end
  end
  if not tem then return end
  local dirs = findPath(p, q, 45, { ignoreNonPathable = true, precision = 1, ignoreCreatures = true, allowUnseen = true, allowOnlyVisibleTiles = false })
  if not dirs or #dirs == 0 then return end
  local l, x, y, fechado = { p.x, p.y }, p.x, p.y, false
  for i = 1, math.min(#dirs, 18) do
    local v = PASSO[dirs[i]]
    if not v then break end
    x, y = x + v[1], y + v[2]
    l[#l + 1], l[#l + 2] = x, y
    if i <= 4 and aqui[x .. "," .. y] then fechado = true end
  end
  if not fechado then return end
  vaga = { q = l, z = p.z, ate = now + 5000 }
  publicar()
end)
function Pala.navePublicar() if Pala.naveOn() or Pala.souReforco() or Pala.naveSolo() then publicar() end end
onAttackingCreatureChange(function() if Pala.naveOn() or Pala.souReforco() or Pala.naveSolo() then schedule(1, publicar) end end) -- o alvo novo sai na hora
macro(100, function()
  if not Pala.naveOn() and not Pala.souReforco() and not Pala.naveSolo() then return end
  local p, t = pos(), g_game.getAttackingCreature()
  local chave = (Pala.meuPk and Pala.meuPk() or "") .. (Pala.focoPk and Pala.focoPk() or "") .. p.x .. "," .. p.y .. "," .. p.z .. "," .. (t and t:getId() or 0) .. "," .. hppercent() .. "," .. n .. situacao
  if chave ~= ultimoTexto or now - publicado > 1000 then
    ultimoTexto = chave
    publicar()
  end
end)

-- ---------------------------------------------------------------- follow
local ordem, ultimoPos, mexeu, feito, alvoT, tentativa, proximo = 0, nil, now, {}, nil, 0, 0
local alvoAndar

-- calcular caminho longe custa caro (ate 1,8 s): o raio acompanha a distancia, e quanto mais demora mais ele espera ate o proximo
local livreEm, relogio = 0, modules.corelib.g_clock
local function medido(f)
  local t = relogio.millis()
  local r = f()
  local custo = relogio.millis() - t
  if custo > 8 then livreEm = now + math.min(4000, custo * 8) end
  return r
end
local function raio(p) return math.max(12, math.min(70, perto(pos(), p) + 10)) end
local function andar(p, precisao)
  -- primeiro um caminho que nao passa por cima de escada nem buraco
  local limpo = perto(pos(), p) > 1 and { pisoLimpo = true, precision = math.max(1, precisao or 1) } or {}
  return Pala.liso(p, { prec = precisao or 1, raio = raio(p), max = 25, dono = "nave", tent = { limpo, {}, { ignoreCreatures = true } } })
end
local caminho = { t = -1e9 }
local function temCaminho(p)
  local d, meu = perto(pos(), p), pos()
  local vale = d <= 8 and 300 or 1200
  if caminho.p and now - caminho.t < vale and perto(caminho.p, p) <= 3 and perto(caminho.meu, meu) <= 3 then return caminho.ok end
  if now < livreEm then return caminho.ok end
  local ok = medido(function() return findPath(meu, p, raio(p), { ignoreNonPathable = true, precision = 1, ignoreCreatures = true, allowUnseen = true }) end) and true or false
  caminho = { t = now, p = copia(p), meu = copia(meu), ok = ok }
  return ok
end
-- ponto mais novo do rastro do lider que eu alcanco daqui
local rastroRuim = {}
local function noRastro(L, p)
  local l = L.ras or {}
  for i = #l, 1, -1 do
    local c = l[i]
    if c.z == p.z and perto(p, c) > 2 and perto(p, c) <= 45 and (rastroRuim[c.n] or 0) < now then
      if temCaminho(c) then return c end
      rastroRuim[c.n] = now + 4000
      return -- um calculo por vez: caminho longe custa caro
    end
  end
end
local function usarEm(p)
  local tile = g_map.getTile(p)
  local coisa = tile and tile:getTopUseThing()
  if coisa then Pala.usoDoBugmap = now g_game.use(coisa) return true end
end

local quemSigo
-- area protegida mais perto que eu conheco neste andar: de onde o lider saiu, ou onde eu e ele chegamos na hunt
local function pzPerto(L, t)
  local p, melhor, d = pos(), nil, nil
  local function olha(q)
    if q and q.z == p.z and (not d or perto(p, q) < d) and perto(p, q) <= 70 then melhor, d = q, perto(p, q) end
  end
  if t and t.pz then olha(t.de) end
  if melhor then return melhor end
  for _, lista in ipairs({ trans, L and L.trans or {} }) do
    for i = #lista, 1, -1 do
      local x = lista[i]
      if x.para.z == p.z and x.pzPara ~= false and perto(p, x.para) <= 70 and not (x.fala and x.fala:sub(1, 1) == "!") then olha(x.para) break end
    end
  end
  return melhor
end
-- em luta o servidor recusa o !templo fora da PZ: anda ate ela primeiro
local function irParaPz(L, t)
  if not isInFight() or isInPz() then return false end
  local q = pzPerto(L, t)
  if not q then return false end
  proximo = now + 250
  if Pala.esperarLock(perto(pos(), q)) then situacao = "parado: esperando o PZ lock" return true end
  situacao = "indo para a PZ, a " .. perto(pos(), q) .. " sqm"
  if player:isWalking() and alvoAndar and perto(alvoAndar, q) == 0 and now - mexeu < 600 then return true end
  alvoAndar = copia(q)
  andar(q, 0)
  return true
end

local function escada(q) return Pala.corEscada(q) end
local function passo(de, dir) local v = PASSO[dir] or { 0, 0 } return { x = de.x + v[1], y = de.y + v[2], z = de.z } end
local function direcao(a, b) for d = 0, 7 do if a.x + PASSO[d][1] == b.x and a.y + PASSO[d][2] == b.y then return d end end end

-- cai num andar errado: volta por onde cai (o degrau de volta fica do lado oposto ao que eu andava)
local caiu
local function voltarDaQueda()
  local p, m = pos(), caiu.t
  if p.z ~= m.para.z or caiu.n >= 24 then caiu = nil return false end
  situacao = "cai no andar errado, voltando"
  if perto(p, m.para) > 0 then
    proximo = now + 250
    if player:isWalking() then return true end
    caiu.n = caiu.n + 1
    if perto(p, m.para) == 1 then g_game.walk(direcao(p, m.para), false) else andar(m.para, 0) end
    return true
  end
  local dx, dy = m.para.x - m.de.x, m.para.y - m.de.y -- para onde a escada me jogou
  local foi = math.abs(dy) == 1 and dx == 0 and (dy > 0 and 2 or 0) or math.abs(dx) == 1 and dy == 0 and (dx > 0 and 1 or 3) or m.dir % 4
  local oposto = (foi + 2) % 4
  local i = caiu.n % 4
  caiu.n, proximo = caiu.n + 1, now + 500
  if i <= 1 then g_game.walk(oposto, false)
  elseif i == 2 then return usarEm(passo(p, oposto)) or usarEm(p) or true
  else
    local tile = g_map.getTile(p)
    local coisa = tile and tile:getTopUseThing()
    if itemAmount(3003) > 0 and coisa then useWith(3003, coisa) else usarEm(p) end
  end
  return true
end

-- repete o que o lider fez para sair deste andar
local function repetir(t)
  local p = pos()
  if t.fala and not t.uso then
    if t.fala:sub(1, 1) == "!" and irParaPz(vivo(quemSigo()), t) then return end
    situacao = "indo por " .. t.fala
    if t.fala:sub(1, 1) ~= "!" and perto(p, t.de) > 0 then return andar(t.de, 0) end
    if t.fala:lower():find("hur") and player:getDirection() ~= t.dir then g_game.turn(t.dir) end
    proximo = now + 2200
    return say(t.fala)
  end
  situacao = "indo pela passagem"
  if t.uso and not (t.uso.com and not FERRAMENTA[t.uso.id]) then
    if perto(p, t.uso.pos) > 1 then
      proximo = now + 250
      return andar(t.uso.pos, 1)
    end
    proximo = now + 700
    if t.uso.com then -- corda ou pa
      local tile = g_map.getTile(t.uso.pos)
      local coisa = tile and tile:getTopUseThing()
      if coisa then useWith(t.uso.id, coisa) end
      return
    end
    tentativa = tentativa + 1
    if tentativa % 4 ~= 0 then return usarEm(t.uso.pos) end
  end
  if perto(p, t.de) > 0 and (tentativa % 5 ~= 4 or perto(p, t.de) > 2) then -- longe da passagem nao chuta passo: caia de volta no teleporte da chegada
    proximo = now + 200
    if player:isWalking() then return end
    if perto(p, t.de) == 1 then -- do lado: um passo so, sem calcular caminho por cima de outra escada
      tentativa, proximo = tentativa + 1, now + 300
      return g_game.walk(direcao(p, t.de), false)
    end
    if not andar(t.de, 1) then
      tentativa = tentativa + 1 -- tem alguem em cima: tenta do lado
      -- perto em linha reta, mas o caminho da a volta (medusa_serpent: 10 sqm viram 28 passos; warlock: 52 viram 82)
      if perto(p, t.de) > 2 then Pala.liso(t.de, { prec = 1, raio = math.min(130, perto(p, t.de) * 2 + 30), max = 25, dono = "nave", tent = { { pisoLimpo = true, precision = 1 }, { ignoreCreatures = true } } }) end
    end
    return
  end
  if tentativa >= 8 and tentativa % 4 == 0 and perto(t.para, { x = 2047, y = 2050, z = t.para.z }) <= 3 and not isInFight() then
    proximo, tentativa = now + 2200, tentativa + 1
    return say("!templo") -- o lider foi parar no templo e nao achei a passagem
  end
  -- esta no ponto exato: o passo do lider, depois os vizinhos que parecem escada, depois usar
  tentativa = tentativa + 1
  proximo = now + 450
  if tentativa % 3 ~= 0 then
    if tentativa <= 2 then return g_game.walk(t.dir, false) end
    local certo = passo(t.de, t.dir) -- so a escada que o lider usou; outra do lado leva para o andar errado
    for d = 0, 7 do
      local q = passo(p, d)
      if escada(q) and (perto(q, certo) == 0 or perto(q, t.de) == 0) then return g_game.walk(d, false) end
    end
    for d = 0, 7 do
      local q = passo(p, d)
      if escada(q) and perto(q, certo) <= 1 then return g_game.walk(d, false) end
    end
    local d = tentativa % 4
    if escada(passo(p, d)) then return end
    return g_game.walk(d, false)
  end
  local v = PASSO[t.dir] or { 0, 0 }
  return usarEm({ x = t.de.x + v[1], y = t.de.y + v[2], z = t.de.z }) or usarEm(p)
end

local function passagem(L, nome)
  local p, melhor = pos(), nil
  local ultima = L.trans and L.trans[#L.trans]
  if ultima and ultima.n < (feito[nome] or 0) then feito[nome] = 0 end -- o lider reiniciou a contagem
  for i = #(L.trans or {}), 1, -1 do
    local t = L.trans[i]
    if t.n > (feito[nome] or 0) and t.de.z == p.z and (t.fala and t.fala:sub(1, 1) == "!" or perto(p, t.de) <= 60) then melhor = t break end
  end
  return melhor
end

local cedeuEm, travaPos, travaEm = -1e9, nil, 0
local presoEm -- quem eu sigo nao passou no teleporte, e o lider ja passou
local function jaFoi(s, nome, p) return s.pos.z ~= p.z or perto(s.pos, p) > 25 or passagem(s, nome) ~= nil end
quemSigo = function()
  if not G.fila then return G.lider end
  -- fila indiana: cada um segue o da frente; se o da frente caiu, segue o lider
  local antes = G.lider
  for _, nome in ipairs(G.membros or {}) do
    if nome == EU then break end
    if vivo(nome) then antes = nome end
  end
  if antes ~= G.lider and Pala.questAtiva() then -- quest: o da frente que eu VEJO. Nao vejo ninguem: vai pelo caminho do lider, que e o certo
    local v
    for _, nome in ipairs(G.membros or {}) do
      if nome == EU then break end
      if vivo(nome) and getPlayerByName(nome) then v = nome end
    end
    if not v then return G.lider end
    antes = v
  end
  -- corredor de 1 sqm: entrei na frente de quem eu sigo e ele nao consegue passar por mim. Abro caminho indo atras do lider
  if antes ~= G.lider and now - cedeuEm > 5000 then
    local a, l, p = vivo(antes), vivo(G.lider), pos()
    if a and l and a.pos.z == p.z and l.pos.z == p.z and perto(p, a.pos) <= 2 and perto(p, l.pos) > 3 and perto(p, l.pos) <= perto(a.pos, l.pos) then
      if travaPos and perto(travaPos, a.pos) <= 2 then if now - travaEm > 1500 then cedeuEm, travaPos = now, nil end
      else travaPos, travaEm = copia(a.pos), now end
    else travaPos = nil end
  end
  if now - cedeuEm < 5000 then return G.lider end
  -- 30/12: o lider entrou no teleporte, o da frente (de outro PC) ficou esperando o aviso, e todos atras dele ficaram parados junto. Cada um passa por si
  if antes ~= G.lider then
    local a, l, p = vivo(antes), vivo(G.lider), pos()
    if a and l and a.pos and l.pos and jaFoi(l, G.lider, p) and not jaFoi(a, antes, p) then
      presoEm = presoEm or now
      if now - presoEm > 800 then return G.lider end
    else presoEm = nil end
  end
  return antes
end

-- o lider precisa passar por onde eu estou: vou para o quadrado livre mais perto que fica fora do caminho dele
local function darVaga(l, p)
  local no = {}
  for i = 1, #l - 1, 2 do no[l[i] .. "," .. l[i + 1]] = i end
  if not no[p.x .. "," .. p.y] then return end -- ja estou fora: espero ele passar
  local fila, visto, ultimo = { { p.x, p.y, 0 } }, { [p.x .. "," .. p.y] = true }, nil
  local h = 1
  while fila[h] and h < 150 do
    local a = fila[h]
    h = h + 1
    for d = 0, 7 do
      local x, y = a[1] + PASSO[d][1], a[2] + PASSO[d][2]
      local k = x .. "," .. y
      if not visto[k] and a[3] < 18 then
        visto[k] = true
        local q = { x = x, y = y, z = p.z }
        local tile = g_map.getTile(q)
        if tile and tile:isWalkable() and tile:isPathable() and not tile:hasCreature() and not Pala.corEscada(q) then
          if not no[k] then return andar(q, 0) end
          if not ultimo or no[k] > ultimo.i then ultimo = { i = no[k], q = q } end
          fila[#fila + 1] = { x, y, a[3] + 1 }
        end
      end
    end
  end
  if ultimo and ultimo.i > no[p.x .. "," .. p.y] then return andar(ultimo.q, 0) end -- so da para recuar: vai o mais longe dele que der
end

local idaEm, planoB, noTemploDesde, templei = -1e9, -1e9, nil, -1e9
local idaSo = false -- estou voltando sozinho para a nave
-- quanto espero no templo pelo lider. Briga acontecendo: ele nao larga a briga para vir me buscar, entao volto logo. Quem ja me matou o limite de vezes nesta hora: nao volto nele
local function esperaTemplo(lid, L)
  local pk = lid.pvp and not lid.pz and lid.pvp or L.pvp and not L.pz and L.pvp
  if not pk then return 120000 end
  local max = tonumber(cfg.limiteMortes) or 0
  for _, r in ipairs(max > 0 and Pala.limiteLista and Pala.limiteLista() or {}) do if r.n >= max and type(r.nome) == "string" and r.nome:lower() == tostring(pk):lower() then return 1e12 end end
  return 10000
end
local perdidoEm, perdidoVi = -1e9, -1e9
local viLiderAqui = false -- renasci no templo: so saio depois de encontrar o lider aqui
local function liderNoTemplo(L) return L.pos.z == 7 and perto(L.pos, { x = 2047, y = 2050, z = 7 }) <= 30 end
function Pala.naveLiderTemplo() local L = vivo(G.lider) return L ~= nil and L.pos ~= nil and liderNoTemplo(L) end
local function seguir()
  local nome = quemSigo()
  local L = vivo(nome) or vivo(G.lider)
  if not L then situacao = "lider fora do ar" return end
  nome = L.nome
  local p, d = pos(), perto(pos(), L.pos)
  if not ultimoPos or perto(p, ultimoPos) > 0 then
    -- atravessou: marca a passagem como feita
    if alvoT and ultimoPos and (p.z ~= ultimoPos.z or perto(p, ultimoPos) > 1) and (perto(p, alvoT.para) <= 4 or p.z == L.pos.z) then
      feito[nome], alvoT, tentativa = alvoT.n, nil, 0
    elseif ultimoPos and p.z ~= ultimoPos.z and p.z ~= L.pos.z and #trans > 0 and trans[#trans].para.z == p.z and not trans[#trans].fala then
      local certo = false
      for _, x in ipairs(L.trans or {}) do certo = certo or perto(p, x.para) <= 4 end
      local u = trans[#trans]
      if not certo and math.max(math.abs(u.para.x - u.de.x), math.abs(u.para.y - u.de.y)) > 3 then
        feito, alvoT, tentativa = {}, nil, 0 -- pisei sem querer num teleporte (o da volta fica do lado da chegada): nao e escada para procurar o degrau. Refaz as passagens do lider a partir daqui
      elseif not certo then
        caiu = { t = trans[#trans], n = 0 }
        Pala.arquivo("piloto.txt", "nave: cai no andar errado em " .. p.x .. "," .. p.y .. "," .. p.z)
      end
    end
    ultimoPos, mexeu = copia(p), now
  end
  if now < proximo then return end
  local dist = math.max(1, G.dist or 1)
  local lid = vivo(G.lider) or L
  if Pala.noTemplo() then
    if liderNoTemplo(lid) then viLiderAqui = true end
  else
    viLiderAqui = true
    -- o lider ja esta no templo e eu posso usar o comando: vai direto
    if liderNoTemplo(lid) and perto(p, lid.pos) > 40 and (not isInFight() or isInPz()) then
      situacao = "indo por !templo"
      if now - templei > 2300 then templei = now say("!templo") end
      return
    end
  end
  if lid.vaga and p.z == lid.pos.z and not isInPz() and perto(p, lid.pos) <= 9 then
    if g_game.isFollowing() then g_game.cancelFollow() end
    situacao = "abrindo passagem"
    if now - ordem >= 200 then ordem = now darVaga(lid.vaga, p) end
    return
  end
  if Pala.noBuraco() then alvoT = nil situacao = "saindo do buraco" return end -- passos.lua: exani tera
  if caiu and p.z == L.pos.z then caiu = nil end
  if caiu and voltarDaQueda() then return end

  if p.z == L.pos.z and d >= 2 and d <= 14 then -- portas.lua: porta fechada no meio
    local q = Pala.portaNoCaminho(L, lid)
    if q then
      situacao = "abrindo a porta"
      if g_game.isFollowing() then g_game.cancelFollow() end
      q = Pala.abrirPorta(q, G.membros)
      if q and now - ordem >= 200 then ordem = now andar(q, 1) end
      return
    end
  end
  -- mesmo andar e com caminho: vai direto
  local atalho -- o lider usou um portal: passar por ele tambem, se for mais perto que ir andando
  if d > 12 and p.z == L.pos.z then -- pode estar a milhares de sqm: o andar dos teleports e a hydra sao o mesmo andar
    atalho = passagem(L, nome)
    if atalho and (atalho.para.z ~= p.z or perto(p, atalho.de) + perto(atalho.para, L.pos) >= d) then atalho = nil end
  end
  -- o lider corre sem parar: se o ponto para onde ele vai esta mais perto de mim do que ele, corto caminho por la
  local rumo = L.pos
  if d > 3 and L.vai and L.vai.z == p.z and p.z == L.pos.z and perto(p, L.vai) + 2 < d then rumo = L.vai end
  local migalha
  if not atalho and p.z == L.pos.z and d > dist and (d > 60 or not temCaminho(rumo)) and not (d > 150 and passagem(L, nome)) then migalha = noRastro(L, p) end -- longe assim e outra parte do mapa: o rastro daqui so faz ir e voltar
  if not atalho and (migalha or d <= 60 and (d <= dist or temCaminho(rumo))) then
    alvoT, tentativa = nil, 0
    -- so da a passagem por feita com o caminho medido AGORA ate ele: com uma medida velha o char achava que ja tinha passado e ficava perdido do lado de ca
    local certo = d <= dist or caminho.ok and caminho.p and perto(caminho.p, L.pos) <= 1 and perto(caminho.meu, p) <= 3
    for _, t in ipairs(certo and L.trans or {}) do if d <= 60 and t.para.z == p.z and perto(p, t.para) <= 150 then feito[nome] = math.max(feito[nome] or 0, t.n) end end
    situacao = d <= dist + 1 and "junto" or "a " .. d .. " sqm"
    if d <= dist then return end
    local c = getCreatureByName(nome)
    if dist == 1 and c and not migalha and rumo == L.pos and not (L.vai and d > 2) and not g_game.isAttacking() then -- sem alvo: o follow do proprio jogo, o mais firme
      if g_game.getFollowingCreature() ~= c and now - ordem > 300 then ordem = now g_game.follow(c) end
      if now - mexeu < 900 then return end
    end
    -- lutando: anda por conta propria, sem soltar o ataque
    local parado = now - mexeu > 450
    if now - ordem < 90 then return end
    if migalha then rumo = migalha end
    ordem, alvoAndar = now, copia(rumo)
    return andar(rumo, dist)
  end

  -- outro andar, ou do outro lado de um portal
  local t = atalho or passagem(L, nome)
  if t and t.para.z == t.de.z + 1 and t.para.x == t.de.x and t.para.y == t.de.y and Pala.ehPrisao(t.de) then -- ele caiu num buraco sem saida e ja vai voltar: nao pulo atras
    situacao = "esperando ele sair do buraco"
    return
  end
  if t and Pala.noTemplo() and (not viLiderAqui or lid.volta) then t = nil end -- ele vem me buscar
  if t then
    if not alvoT or alvoT.n ~= t.n then alvoT, tentativa = t, 0 end
    if g_game.isFollowing() then g_game.cancelFollow() end
    return repetir(t)
  end
  if irParaPz(L) then return end
  situacao = "PERDIDO"
  if now - perdidoVi > 3000 then perdidoEm = now end
  perdidoVi = now
  if now - perdidoEm > 6000 and (feito[nome] or 0) > 0 then feito[nome] = 0 return end -- posso ter marcado uma passagem que nao fiz: olha todas de novo
  if now - perdidoEm > 20000 and not Pala.noTemplo() and (not isInFight() or isInPz()) and now - templei > 60000 then -- recomeca do templo, pelo caminho do lider
    templei, perdidoEm, feito[nome] = now, now, 0
    Pala.arquivo("piloto.txt", "nave: perdido em " .. p.x .. "," .. p.y .. "," .. p.z .. ", recomeco do templo")
    return say("!templo")
  end
  if now - planoB > 5000 and not isInFight() and not Pala.noTemplo() then -- no templo nao sai procurando escada
    planoB = now
    -- lider no templo: vai de comando
    if perto(L.pos, { x = 2047, y = 2050, z = L.pos.z }) <= 30 and not (p.z == 7 and Pala.noTemplo()) then return say("!templo") end
    -- lider em outro andar e eu nao vi por onde: escada mais perto dele que eu alcance
    if L.pos.z ~= p.z then
      local melhor, melhorD
      for dx = -12, 12 do
        for dy = -12, 12 do
          local q = { x = p.x + dx, y = p.y + dy, z = p.z }
          local cor = g_map.getMinimapColor(q)
          if cor >= 210 and cor <= 213 then
            local dd = math.max(math.abs(q.x - L.pos.x), math.abs(q.y - L.pos.y))
            if not melhorD or dd < melhorD then melhor, melhorD = q, dd end
          end
        end
      end
      if melhor then
        situacao = "procurando a escada"
        if perto(p, melhor) <= 1 then usarEm(melhor) end
        return andar(melhor, 0)
      end
    end
  end
  -- estou no templo e o lider na hunt: ele vem me buscar (sair sozinho mata). So vou se ele nao voltar em 2 min
  if not Pala.noTemplo() then noTemploDesde = nil else noTemploDesde = noTemploDesde or now end
  if noTemploDesde then situacao = "no templo, esperando o lider" end
  if cfg.naveVolta and noTemploDesde and lid.cave and cfg.rotas[lid.cave] and now - noTemploDesde > esperaTemplo(lid, L) and now - idaEm > 60000 then -- a hunt quem sabe e o lider: o da frente na fila (L) nao informa, e o ultimo ficava no templo para sempre
    idaEm, idaSo = now, true
    cfg.autoCave = false
    CaveBot.setCurrentProfile(lid.cave)
    CaveBot.setOff()
    situacao = "voltando para a hunt"
    Pala.arquivo("piloto.txt", "nave: voltando sozinho para " .. lid.cave .. (lid.pvp and ", a briga continua" or ""))
    Pala.iniciarIda("voltar para a nave", true, true)
  end
end

-- ---------------------------------------------------------------- ataque
local atacou, seguroAntes = 0, nil
local function minhaVez(ePlayer) -- quantos MCs batem: voce escolhe; em player o Primot permite no maximo 3 (regra 13)
  if ePlayer then return table.contains(G.batem or {}, EU) or minhaPosicao() <= math.min(G.qPlayer or 3, MAX_MC_PVP) end
  return minhaPosicao() <= (G.qMonstro or 20)
end
function Pala.naveVez(ePlayer) return minhaVez(ePlayer) end
-- o servidor so deixa 2 MCs do mesmo dono atacarem o mesmo player ("You cannot attack with multi clients characters").
-- Entram os 2 que mais batem; o outro ajuda com cura, parede e corpo. Todos fazem a mesma conta e chegam no mesmo resultado
-- Ordem pelo dano medido em player no Primot: EK (exori gran e prime, uns 940 por golpe), RP, MS (uns 700 somando SD), ED.
-- O paralyze do druid conta como ataque. Com a runa na bp a 2a vaga e SEMPRE dele (vem antes do dano: sem paralyze o alvo foge);
-- o outro mage joga MW. Sem runa, morto ou longe, a vaga volta para quem bate mais.
local FORCA = { EK = 1, RP = 2, MS = 3, ED = 4 }
local MAX_ATACANDO = 2
-- VOCE ESCOLHE os 2 na aba Nave (G.batem). Se um dos escolhidos morrer ou estiver longe, a vaga dele vai para o proximo ate ele voltar.
-- Char de amigo, de outro PC, nao entra nesta conta: cada PC tem os seus 2.
-- O reforco que chegou entra na frente, ou no lugar de quem cedeu a vaga para ele
-- Quem entra na hunt primeiro (o EK, que e o lider) via os escolhidos ainda na PZ, achava que estava sozinho e pegava a vaga: o servidor recusava
-- os dois a briga inteira. No comeco da briga a vaga deles fica guardada: 8 s para chegarem. Mortos, no templo ou longe demais nao seguram nada
local perguntou, brigaEm = -1e9, -1e9
-- escolhido que estava comigo ha pouco e ainda passa pela escada ou pelo portal: a distancia da 999 e o lider pegava a vaga por um instante.
-- Bastava isso para o servidor contar 3 e recusar o druid por varios segundos
local comigo = {}
macro(300, function() for _, n in ipairs(membros()) do local s = n ~= EU and vivo(n) if s and s.pos and perto(pos(), s.pos) <= 45 then comigo[n] = now end end end)
local ESPERA_ESCOLHIDO = 8000
-- cada um na sua: no mesmo player o servidor so aceita 2 dos meus. Quem ja esta em cima dele com a mesma briga entra na conta, e todos chegam no mesmo resultado
function Pala.soloBato()
  local alvo = Pala.focoPk() or Pala.pvpAtivo()
  if not alvo then return true end
  local function k(voc, runa) return voc == "ED" and runa and 1.5 or FORCA[voc] or 5 end
  local c = Pala.cercoEstado and Pala.cercoEstado()
  local l = { { n = EU, k = k(cfg.voc, c and c.r and c.r.pr), l = lvl() } }
  for _, x in ipairs(conhecidos) do
    local s = vivo(x.nome)
    if s and (s.hp or 0) > 0 and not s.pz and not s.ret and s.pos and perto(pos(), s.pos) <= 12 and (s.foco == alvo or s.pvp == alvo) then
      l[#l + 1] = { n = x.nome, k = k(s.voc, type(s.cerco) == "table" and s.cerco.r and s.cerco.r.pr), l = tonumber(s.lvl) or 0 }
    end
  end
  table.sort(l, function(a, b) if a.k ~= b.k then return a.k < b.k end if a.l ~= b.l then return a.l > b.l end return a.n < b.n end)
  for i = 1, math.min(MAX_ATACANDO, #l) do if l[i].n == EU then return true end end
  return false
end
function Pala.souAtacante()
  if now - perguntou > 5000 then brigaEm = now end
  perguntou = now
  local r = Pala.reforcoAtual()
  if r and r.fase ~= "chegou" then r = nil end
  local junto = r and r.para and r or nil -- socorro de uma nave inteira: todos ja estao em membros()
  if junto then r = nil end
  if Pala.naveSolo() then return Pala.soloBato() end
  if not Pala.naveOn() and not (r and r.nome == EU) then return not Pala.foraDaBriga() end
  if Pala.foraDaBriga() then return false end
  local batem, l = G.batem or {}, {}
  local meusN = 1
  for _, n in ipairs(membros()) do if n ~= EU and (not G.rede or Pala.meuChar(n)) then meusN = meusN + 1 end end
  local cheia = junto or meusN >= 4 -- nave de 4 (lutam 3): o RP e o ED batem (dano + paralyze), o EK trapa, chuta e joga MW
  local herda = false
  for _, n in ipairs(r and r.sai or {}) do herda = herda or table.contains(batem, n) end
  local function por(nome, voc, nivel, lider, runa)
    if Pala.reforcoSai(nome) then return end
    local k = lider and #batem == 0 and 0 or voc == "ED" and runa and (#batem > 0 and 0.5 or 1.5) or FORCA[voc] or 5 -- faltou um dos escolhidos: a vaga vai para o paralyze antes do knight
    if r and nome == r.nome then k = #batem == 0 and 0.5 or herda and -1 or k + 10 end
    if r and #batem == 0 and voc == "ED" and runa then k = 0.6 end -- com o reforco batendo, o paralyze continua com a 2a vaga
    if cheia and voc == "ED" and runa and #batem == 0 then k = 0.95 end
    if cheia and voc == "RP" and #batem == 0 and k > 0.9 then k = 0.9 end -- o RP e muito mais forte: ele bate, o ED paralisa, o EK trapa
    if table.contains(batem, nome) then k = -1 end
    table.insert(l, { nome = nome, k = k, lvl = nivel or 0 })
  end
  local L = vivo(G.lider)
  local manual = not Pala.revidando() -- alvo marcado na mao: o lider sempre bate
  local c = Pala.cercoEstado and Pala.cercoEstado()
  por(EU, cfg.voc, lvl(), manual and EU == G.lider, c and c.r.pr)
  local nomes = { G.lider }
  for _, n in ipairs(membros()) do table.insert(nomes, n) end
  if r then table.insert(nomes, r.nome) end
  for _, n in ipairs(nomes) do
    local s = n ~= EU and vivo(n)
    local chegando = s and now - brigaEm < ESPERA_ESCOLHIDO and table.contains(batem, n) and not s.ret and (perto(pos(), s.pos) <= 45 or now - (comigo[n] or -1e9) < 12000 and not (s.pz and s.pos.z == 7 and perto(s.pos, { x = 2047, y = 2050, z = 7 }) <= 30))
    if s and (not G.rede or Pala.meuChar(n)) and (s.hp or 0) > 0 and (chegando or not s.pz and perto(pos(), s.pos) <= 12) then por(n, s.voc, s.lvl, manual and n == G.lider, type(s.cerco) == "table" and s.cerco.r and s.cerco.r.pr) end
  end
  table.sort(l, function(a, b) if a.k ~= b.k then return a.k < b.k end if a.lvl ~= b.lvl then return a.lvl > b.lvl end return a.nome < b.nome end)
  for i = 1, math.min(MAX_ATACANDO, #l) do if l[i].nome == EU then return true end end
  return false
end
function Pala.naveLider() return vivo(G.lider) end
function Pala.naveSaindo() if Pala.voltando() then return true end local l = Pala.naveMC() and vivo(G.lider) return l and l.volta or false end
-- o lider marcou um player e NAO e um dos 2 que batem: ele so aponta o alvo. Os escolhidos batem e ele ajuda
local marcado
function Pala.alvoMarcado()
  if not marcado then return end
  if not souLider() or isInPz() or Pala.ignorado(marcado.nome) or Pala.protegido(marcado.nome) then marcado = nil return end
  local c = g_map.getCreatureById(marcado.id) or getPlayerByName(marcado.nome)
  local o = c and c:getHealthPercent() > 0 and c:getPosition()
  if o and o.z == posz() then marcado.t = now return c end
  if now - marcado.t > 6000 or c and c:getHealthPercent() <= 0 then marcado = nil end
end
macro(100, function()
  if not souLider() then return end
  local t = g_game.getAttackingCreature()
  if t and t:isPlayer() and not Pala.revidando() and #(G.batem or {}) > 0 and not Pala.souAtacante() and not Pala.aliado(t) then
    if not marcado or marcado.id ~= t:getId() then Pala.aviso("ALVO: " .. t:getName() .. ". Batem: " .. table.concat(G.batem, " e ") .. ".", "perigo") end
    marcado = { id = t:getId(), nome = t:getName(), t = now }
    g_game.cancelAttack()
    return publicar()
  end
  local c = Pala.alvoMarcado()
  if c and (Pala.revidando() or t and t:isPlayer() and t ~= c) then marcado = nil
  elseif c and not t and Pala.souAtacante() and now - (marcado.bati or -1e9) > 700 then marcado.bati = now g_game.attack(c) end -- os escolhidos cairam: ele entra
end)
onKeyDown(function(k) if k == "Escape" and marcado then marcado = nil publicar() end end)
-- o player que o lider marcou na mao, mesmo que este MC esteja sem vaga para bater nele
function Pala.alvoDoLider()
  local m = Pala.alvoMarcado()
  if m then return m, { cz = true } end
  local L = Pala.naveMC() and vivo(G.lider)
  if not L or Pala.foraDaBriga() or not L.alvo or not L.alvo.player or isInPz() then return end
  local c = g_map.getCreatureById(L.alvo.id) or getPlayerByName(L.alvo.nome)
  if c and c:isPlayer() and not c:isLocalPlayer() and not Pala.aliado(c) and c:getPosition() and c:getPosition().z == posz() then return c, L end
end
function Pala.naveEstados() -- so para quem e da nave: o char que caca sozinho nao tem nada a ver com a stamina, o PK ou a vida deles
  local l = {}
  if Pala.naveSolo() then -- cada um na sua: so conta quem esta aqui comigo, na mesma briga
    local alvo = Pala.pvpAtivo()
    for _, x in ipairs(alvo and conhecidos or {}) do
      local s = vivo(x.nome)
      if s and s.pos and (s.pvp == alvo or s.foco == alvo) and perto(pos(), s.pos) <= 20 then l[#l + 1] = s end
    end
    return l
  end
  local r = Pala.reforcoAtual()
  if r and (r.fase ~= "chegou" or r.para) then r = nil end -- nave inteira ajudando: ja vem em membros()
  if G.lider ~= EU and not table.contains(membros(), EU) and not (r and r.nome == EU) then return l end
  for _, nome in ipairs(G.on and membros() or {}) do local s = vivo(nome) if s and nome ~= EU and not Pala.reforcoSai(nome) then table.insert(l, s) end end
  if r and r.nome == EU then local s = vivo(G.lider) if s then table.insert(l, s) end
  elseif r then local s = vivo(r.nome) if s then table.insert(l, s) end end -- o reforco na briga conta como um de nos
  return l
end
local function atacarComLider()
  local L = vivo(G.lider)
  local atual = g_game.getAttackingCreature()
  if not L or not G.ataque then return end
  if g_game.getChaseMode() == 1 then g_game.setChaseMode(0) end -- quem decide onde andar e o follow
  local a = L.alvo
  local c = a and g_map.getCreatureById(a.id)
  if c and (Pala.daNave(c:getName()) or c:isNpc() or c:isPlayer() and Pala.aliado(c)) then c = nil end
  if c and (not minhaVez(c:isPlayer()) or c:isPlayer() and not Pala.souAtacante()) then c = nil end
  if c and c:getPosition() and c:getPosition().z == posz() and perto(pos(), c:getPosition()) <= 9 then
    if atual ~= c and now - atacou > 150 then
      atacou = now
      if c:isPlayer() and g_game.isSafeFight() then seguroAntes = true g_game.setSafeFight(false) end
      g_game.attack(c)
    end
    return
  end
  if Pala.cacaCorre() then -- atras do rastro: passa reto, so bate em bicho que me prende
    return Pala.correrDireto(L.pos, perto(pos(), L.pos) <= 2)
  end
  -- o lider soltou: ninguem fica batendo em player sozinho
  if atual and (atual:isPlayer() or not minhaVez(false)) then g_game.cancelAttack() atual = nil end
  if seguroAntes and not (a and a.player) and not Pala.maoFechada() then seguroAntes = nil g_game.setSafeFight(true) end
  if not G.monstros or not minhaVez(false) or atual or isInPz() then return end
  local melhor, md
  if Pala.questAtiva() then -- na quest todos batem no mesmo: o bicho mais perto de quem tanca, ate 7 sqm, sem sair da fila
    for _, m in ipairs(getSpectators(false)) do
      if m:isMonster() and m:getHealthPercent() > 0 then
        local p = m:getPosition()
        local d = perto(pos(), p)
        local q = perto(L.pos, p) * 10 + d
        if d <= (cfg.voc == "EK" and 1 or 7) and (not md or q < md) and canShoot(p, 7) then melhor, md = m, q end
      end
    end
    if melhor and now - atacou > 300 then atacou = now g_game.attack(melhor) end
    return
  end
  for _, m in ipairs(getSpectators(false)) do
    if m:isMonster() and m:getHealthPercent() > 0 then
      local q = perto(pos(), m:getPosition())
      if q <= 4 and (not md or q < md) and canShoot(m:getPosition(), 7) then melhor, md = m, q end
    end
  end
  if melhor and now - atacou > 300 then atacou = now g_game.attack(melhor) end
end

-- COMBO: cada clique solta o golpe mais forte de cada grupo: SD (ou Mega SD) ou a melhor magia, mais a especial.
-- Se a recarga ainda nao acabou, segura e solta assim que der (ate 1,5 s)
local golpe
function Pala.combando() return golpe ~= nil end
function Pala.comboLocal(id)
  local c = id and g_map.getCreatureById(id) or Pala.alvo()
  if not c or Pala.daNave(c:getName()) or not c:getPosition() or perto(pos(), c:getPosition()) > 8 then return false end
  if Pala.naveMC() and not minhaVez(c:isPlayer()) or c:isPlayer() and not Pala.souAtacante() then return false end
  if g_game.getAttackingCreature() ~= c then g_game.attack(c) end
  golpe = { id = c:getId(), ate = now + 1500 }
  return true
end
local function melhorMagia(lista, d)
  local melhor
  for _, w in ipairs(lista) do
    local s = SPELLS[w]
    if s and not s.forma and d <= (s.r or 1) and Pala.canCast(w) and (not melhor or s.p > SPELLS[melhor].p) then melhor = w end
  end
  return melhor
end
macro(50, function()
  if not golpe then return end
  local c = g_map.getCreatureById(golpe.id)
  if now > golpe.ate or golpe.g1 and golpe.esp or not c or c:getHealthPercent() <= 0 or not c:getPosition() or c:getPosition().z ~= posz() then golpe = nil return end
  local d = perto(pos(), c:getPosition())
  if not golpe.g1 and Pala.recarga(1) >= 1 then
    local w = melhorMagia(Pala.voc().ataque, d)
    local runa
    for _, x in ipairs(RUNAS) do if not x.area and lvl() >= x.lvl and itemAmount(x.id) > 0 and (not runa or x.p > runa.p) then runa = x end end
    if runa and d <= 7 and canShoot(c:getPosition(), 8) and (not w or runa.p * (PESO_RUNA[cfg.voc] or 1) * (cfg.voc == "EK" and 2 or 1) >= SPELLS[w].p or cfg.comboSd) and Pala.useRune(runa.id, c, runa.cd) then golpe.g1 = true
    elseif w and Pala.cast(w) then golpe.g1 = true end
    return
  end
  if not golpe.esp then
    local w = melhorMagia(Pala.voc().especial, d)
    if not w or Pala.cast(w) then golpe.esp = true end
  end
end)

-- ---------------------------------------------------------------- ciclo
local sairAte, maoAte = 0, 0
local arqAntes = arqGrupo(cfg.naveN)
function Pala.naveTrocouArquivo() arqAntes = arqGrupo() end
macro(50, function()
  local arq = arqGrupo()
  local novo = lerGrupo(arq)
  if arq ~= arqAntes then -- entrei na briga da outra nave, ou voltei para a minha: so troca o time, a cacada continua guardada
    arqAntes = arq
    G = novo or { on = false }
    if g_game.isFollowing() then g_game.cancelFollow() end
    if Pala.naveMC() then if CaveBot.isOn() then CaveBot.setOff() end if TargetBot.isOn() then TargetBot.setOff() end end
    return publicar()
  end
  if novo and novo.id ~= G.id then
    local era = Pala.naveMC()
    G = novo
    if era and not Pala.naveMC() then
      situacao = ""
      if G.on then Pala.aviso("NAVE: este char saiu.") end
      if G.on and cfg.naveCacava and cfg.naveAceita and cfg.afk then cfg.querCacar = true CaveBot.setOn() TargetBot.setOn() end
      cfg.naveCacava = nil
    end
    if (era or Pala.naveMC()) and (not Pala.naveMC() or not G.follow) and g_game.isFollowing() then g_game.cancelFollow() g_game.stop() end
    if Pala.naveMC() and not era then
      cfg.naveCacava = CaveBot.isOn() or cfg.querCacar or nil -- estava cacando sozinho: volta a cacar quando sair da nave
      cfg.querCacar = false
      if CaveBot.isOn() then CaveBot.setOff() end
      if TargetBot.isOn() then TargetBot.setOff() end
      Pala.aviso("NAVE: seguindo " .. tostring(G.lider) .. ".", "ok")
    elseif not G.on then situacao = "" end
  end
  local o = ler("ordem")
  if o and o.id ~= ordemVista then
    ordemVista = o.id
    if o.acao == "voltar" and os.time() - (o.hora or 0) <= 10 and EU ~= G.lider and not cfg.naveAceita and table.contains(o.so or {}, EU)
      and (o.manual or cfg.naveParouEm and os.time() - cfg.naveParouEm < 900) then -- sozinho so volta quem parou agora ha pouco; o resto, so se voce escolher
      cfg.naveAceita, cfg.naveParouEm = true, nil
      Pala.refresh("naveAceita")
      Pala.aviso("NAVE: o lider chamou, voltei.", "ok")
    end
    if Pala.naveOn() and os.time() - (o.hora or 0) <= 10 and (o.nave or 1) == cfg.naveN then
      if o.acao == "combo" then if EU ~= o.de then Pala.comboLocal(o.alvo) end
      elseif o.acao == "deslogar" then
        if souLider() then Pala.soltouMcs = now else sairAte = now + 15000 end -- o lider NUNCA sai: so os MCs
      elseif o.acao == "party" then
        if souLider() then
          for _, nome in ipairs(G.membros or {}) do local c = getCreatureByName(nome) if c and not c:isPartyMember() then g_game.partyInvite(c:getId()) end end
          schedule(2500, function() Pala.ligarShare() end)
        else
          schedule(900, function() local c = getCreatureByName(G.lider) if c and not player:isPartyMember() then g_game.partyJoin(c:getId()) end end)
        end
      end
    end
  end
  if not Pala.naveMC() or hppercent() <= 0 then return end
  local boss = Pala.bossSegura()
  if boss then
    situacao = boss
    if g_game.isFollowing() then g_game.cancelFollow() end
    if CaveBot.isOn() then CaveBot.setOff() end
    if not Pala.bossando() and TargetBot.isOn() then TargetBot.setOff() end
    return
  end
  if Pala.indo() then
    local lid = idaSo and vivo(G.lider)
    if not lid or not liderNoTemplo(lid) then return end
    idaSo = false -- ele voltou ao templo no meio da minha ida: espero ou volto para junto dele
    Pala.cancelarIda()
  end
  idaSo = false
  if #Pala.teclasDeAndar() > 0 then maoAte = now + 1500 end -- voce pegou este char na mao: solta enquanto anda
  if now < maoAte then
    if g_game.isFollowing() then g_game.cancelFollow() end
    situacao = "na mao"
    return
  end
  if CaveBot.isOn() then CaveBot.setOff() end
  if TargetBot.isOn() then TargetBot.setOff() end
  if pendente() and G.div == (divisao() or {}).id then -- o meu lider ja foi: termino de ir para o templo e troco de nave la
    situacao = "indo ao templo: trocando de nave"
    return Pala.sairDaBriga()
  end
  if Pala.reforcoSai(EU) or Pala.sobroNaBriga() and Pala.revidando() then
    local r = Pala.reforcoAtual()
    situacao = r and not r.quatro and "fora: o " .. r.nome .. " entrou" or "fora: na briga lutam so 3"
    return Pala.sairDaBriga()
  end
  if Pala.salvarAnda() then situacao = "SALVANDO " .. tostring(Pala.salvandoQuem()) return end -- salvar.lua: colando em quem ficou sem mana
  if Pala.revidando() and not Pala.revideSemPista() and not Pala.questAtiva() then situacao = "REVIDANDO " .. tostring(Pala.focoPk()) return end -- revide.lua cuida do ataque e do follow
  atacarComLider()
  if Pala.exetaIndo() then situacao = "EXETA no mago" return end
  if Pala.correrAtras() then situacao = "NO ALVO" if g_game.isFollowing() then g_game.cancelFollow() end return end
  if Pala.comprandoStamina() then situacao = "comprando stamina" return end
  if Pala.recompensaAnda() then situacao = "RECOMPENSA DIARIA" if g_game.isFollowing() then g_game.cancelFollow() end return end
  if Pala.cofreAnda() then situacao = Pala.cofreTexto() if g_game.isFollowing() then g_game.cancelFollow() end return end
  if G.follow and minhaPosicao() <= (G.qSegue or 20) then seguir() else situacao = G.follow and "sem seguir" or "follow desligado" end
end)
-- party sozinha, sempre com a exp dividida
-- escudo do lider: 4 = party sem shared, 6 = shared valendo, 8 e 10 = shared ligado mas alguem fora da regra (level, distancia ou parado)
local pediuShare, avisouShare = -1e9, -1e9
local function shared() local e = player:getShield() return e == 6 or e == 8 or e == 10 end
local function ligarShare()
  if player:getShield() ~= 4 or now - pediuShare < 2500 then return end
  if isInFight() and not isInPz() then return end -- em luta o servidor recusa
  pediuShare = now
  pcall(function() g_game.partyShareExperience(true) end)
end
Pala.ligarShare = ligarShare
-- SOCORRO ENTRE PCs: longe, cada nave na sua party. Quem vai ajudar sai da dele ainda no templo (em luta o servidor nao deixa) e, chegando perto,
-- entra na party de quem esta apanhando. Acabou, cada um volta para a sua
local pvpEm = -1e9
local function indoAjudar()
  if Pala.socorroAjudando() then return true end
  local r = G.rede and Pala.reforcoAtual() return r and r.para and table.contains(r.vem or {}, EU) and r or nil
end
macro(300, function()
  if not G.rede or not cfg.naveParty or not Pala.naveOn() or hppercent() <= 0 or Pala.socorroAjudando() then return end
  if Pala.pvpAtivo() then pvpEm = now end
  local outra = Pala.outraNave()
  if not outra or not outra.on then return end
  local e, r = player:getShield(), indoAjudar()
  local dentro = e >= 3 and e <= 10
  local gente = { outra.lider }
  for _, x in ipairs(outra.membros or {}) do gente[#gente + 1] = x end
  if r then
    if dentro then
      if r.fase == "vindo" and (Pala.noTemplo() or isInPz()) and not isInFight() and now - (Pala.saiuParty or -1e9) > 2000 then Pala.saiuParty = now g_game.partyLeave() end
      return
    end
    for _, x in ipairs(gente) do local c = getPlayerByName(x) if c and c:getShield() == 1 then return g_game.partyJoin(c:getId()) end end
    return
  end
  if souLider() and now - pvpEm < 60000 and (not dentro or e == 4 or e == 6 or e == 8 or e == 10) then
    for _, x in ipairs(gente) do
      local c = getPlayerByName(x)
      if c and c:getShield() == 0 and not c:isPartyMember() and now - (Pala.convidou or -1e9) > 300 then Pala.convidou = now return g_game.partyInvite(c:getId()) end
    end
  end
end)
-- CHEGOU NO TEMPLO: todos saem da party e a nave monta de novo do zero. Quem morreu volta sem party e os outros ficavam presos na velha
local foraEm, refeita, refazEm = -1e9, true, -1e9
function Pala.refazendoParty() return not refeita and now - refazEm < 6000 end
macro(300, function()
  if not cfg.naveParty or not Pala.naveOn() or Pala.amigosParty() or hppercent() <= 0 then return end
  if not Pala.noTemplo() then foraEm, refeita, refazEm = now, false, -1e9 return end
  if refeita or isInFight() and not isInPz() then return end
  local e = player:getShield()
  if e < 3 or e > 10 then refeita, refazEm = true, -1e9 return end -- ja estou sem party: agora e so entrar na nova
  if refazEm < 0 then refazEm = now end
  -- com a espadinha de luta o servidor pode nao deixar sair: continua tentando ate conseguir, sem encher a tela
  if now - (Pala.saiuParty or -1e9) > (isInFight() and 3000 or 1200) then Pala.saiuParty = now g_game.partyLeave() end
end)
-- falta alguma coisa na party? (o lider so sai do templo com o shared ligado)
local function faltaParty()
  if juncao() or indoAjudar() or not cfg.naveParty or #(G.membros or {}) == 0 or Pala.amigosParty() then return end
  if Pala.refazendoParty() then return EU, "refazendo a party" end
  local juntos = 0
  for _, nome in ipairs(G.membros) do
    local c = getCreatureByName(nome)
    if c and not c:isPartyMember() then return nome, "entrando na party" end
    if c then juntos = juntos + 1 end
  end
  if juntos > 0 and not shared() then ligarShare() return EU, "ligando o shared" end
end
macro(1000, function()
  if not Pala.naveOn() or not cfg.naveParty or Pala.amigosParty() or juncao() or indoAjudar() or Pala.refazendoParty() then return end
  if souLider() then
    local e = player:getShield()
    if (G.rede or cfg.socParty) and (e == 3 or e == 5 or e == 7 or e == 9) then -- lider da minha nave dentro da party de outro: a ajuda acabou, volto para a minha
      if (not isInFight() or isInPz()) and now - (Pala.saiuParty or -1e9) > 3000 then Pala.saiuParty = now g_game.partyLeave() end
      return
    end
    local fora = false
    for _, nome in ipairs(G.membros or {}) do
      local c = getCreatureByName(nome)
      if c and not c:isPartyMember() then
        fora = true
        if c:getShield() ~= 2 and now - (Pala.convidou or -1e9) > 1500 then Pala.convidou = now g_game.partyInvite(c:getId()) return end -- 2: ja convidado
      end
    end
    if not fora then ligarShare() end
    -- escudo 10 tambem aparece quando alguem passou um tempo sem bater: isso volta sozinho. So avisa com motivo de verdade
    if player:getShield() == 10 and now - avisouShare > 180000 then
      local min, max, quem, longe = lvl(), lvl(), nil, nil
      for _, nome in ipairs(G.membros or {}) do
        local s = vivo(nome)
        if s and s.lvl then
          if s.lvl < min then min, quem = s.lvl, nome end
          max = math.max(max, s.lvl)
          if perto(pos(), s.pos) > 30 then longe = nome end
        end
      end
      if min < math.ceil(max * 2 / 3) then
        avisouShare = now
        Pala.aviso("Shared: " .. tostring(quem or EU) .. " (" .. min .. ") precisa de level " .. math.ceil(max * 2 / 3) .. " para dividir com o " .. max .. ".", "perigo")
      elseif longe and not isInPz() then
        avisouShare = now
        Pala.aviso("Shared: " .. longe .. " esta longe demais.", "perigo")
      end
    end
  else
    local c = getCreatureByName(G.lider or "")
    local e = player:getShield()
    if c and (dividida() or G.rede or cfg.socParty) and e >= 3 and e <= 10 and not c:isPartyMember() and (not isInFight() or isInPz()) and now - (Pala.saiuParty or -1e9) > 3000 then -- ainda na party da outra nave
      Pala.saiuParty = now
      return g_game.partyLeave()
    end
    if c and c:getShield() == 1 then cfg.naveNaParty = true g_game.partyJoin(c:getId()) end -- 1: ele me convidou
  end
end)
-- caiu a conexao (server save) no meio da hunt: a party volta sem o shared e em luta o servidor nao deixa ligar.
-- Antes ficava horas sem dividir a exp. Agora passa no templo, liga e volta para a mesma hunt
local semShareEm, foiShareEm = nil, -1e9
macro(2000, function()
  local function ok()
    if not souLider() or not cfg.naveParty or not cfg.afk or not Pala.naveOn() or #(G.membros or {}) == 0 or Pala.amigosParty() or juncao() or indoAjudar() then return end
    if hppercent() <= 0 or isInPz() or Pala.voltando() or Pala.pvpAtivo() or Pala.cacaAtiva() or not Pala.cacando() then return end
    local e = player:getShield()
    if e ~= 0 and e ~= 4 then return end
    local juntos = 0
    for _, nome in ipairs(G.membros) do if getCreatureByName(nome) then juntos = juntos + 1 end end
    return juntos > 0
  end
  if not ok() then semShareEm = nil return end
  semShareEm = semShareEm or now
  if now - semShareEm < 60000 or now - foiShareEm < 900000 then return end
  foiShareEm, semShareEm = now, nil
  Pala.voltarTemplo("party sem exp dividida: religando", "cave")
end)
-- saiu da nave: sai tambem da party em que a nave me colocou
macro(2000, function()
  if not cfg.naveNaParty or Pala.naveOn() or Pala.amigosParty() then return end
  local e = player:getShield()
  if e ~= 3 and e ~= 5 and e ~= 7 and e ~= 9 then cfg.naveNaParty = nil return end
  if isInFight() and not isInPz() then return end -- em luta o servidor nao deixa sair
  g_game.partyLeave()
end)
macro(700, function()
  if now < sairAte and not souLider() and not isInFight() then g_game.safeLogout() end
end)

-- morreu na nave: clica em OK sozinho e volta
local morto
macro(500, function()
  if not Pala.naveMC() then return end
  local janela = modules.game_playerdeath.deathWindow
  if not janela then morto = nil return end
  morto = morto or now
  if now - morto > 3000 then morto = now + 10000 janela.onEnter() end
end)

-- ---------------------------------------------------------------- bless e mortes
-- cada char da nave cuida do proprio bless quando chega no templo
local pediuBless, blessPronto = -1e9, false
onTextMessage(function(_, text)
  if now - pediuBless > 2500 then return end
  local r = Pala.lerBless(text)
  if r == "sem" then
    if not Pala.semBless then Pala.aviso("SEM GOLD para o !bless: pedindo para os seus outros chars.", "perigo") end
    Pala.semBless, pediuBless = true, -1e9
    Pala.faltouGold("o bless", text)
  elseif r == "ok" then Pala.semBless, blessPronto, pediuBless = nil, true, -1e9 end
end)
Pala.naveMortes = 0
local vivoAntes = true
macro(1000, function()
  local vivoAgora = hppercent() > 0
  if vivoAntes and not vivoAgora then Pala.naveMortes, blessPronto = Pala.naveMortes + 1, false publicar() end
  vivoAntes = vivoAgora
  if not Pala.naveMC() or not vivoAgora then return end
  if not Pala.noTemplo() then blessPronto = false return end
  blessPronto = Pala.blessOk() -- quem pede e a bless.lua. Aqui so escuto a recusa por falta de gold
  if not blessPronto then pediuBless = now end
end)

-- quem faz parte da nave agora: visto como membro nos ultimos 3 minutos (morto que esta relogando continua contando)
local equipe, mortesVistas = {}, {}
local semEspera = {} -- esperei e ele nao recuperou: segue sem esperar por isso durante 10 min (antes contava os 150 s de novo, para sempre)
local function faltando(raio)
  for nome, visto in pairs(equipe) do
    if now - visto > 180000 or not table.contains(G.so or {}, nome) then equipe[nome] = nil
    elseif Pala.reforcoSai(nome) then -- ficou no templo de proposito: o limite e 3 na briga
    else
      local s = vivo(nome)
      if not s then return nome, "relogando" end
      if s.hp <= 0 then return nome, "morto" end
      if perto(pos(), s.pos) > raio then return nome, "longe" end
      if s.semBless and not cfg.afkSemBless then return nome, "sem gold para o !bless" end
      if s.bl == false and not cfg.afkSemBless and s.pos and s.pos.z == 7 then return nome, "pegando bless" end -- ninguem da nave sai sem
      if (s.hp or 100) < 80 or (s.voc == "ED" or s.voc == "MS") and (s.mp or 100) < 70 then
        if now - (semEspera[nome] or -1e9) > 600000 then return nome, "recuperando" end
      else semEspera[nome] = nil end
    end
  end
end
-- acabei de carregar (morri com a nave): os MCs ainda estao relogando e nunca foram vistos aqui. Sem isto o lider saia do templo sem eles
if souLider() and Pala.noTemplo() then for _, nome in ipairs(G.membros or {}) do equipe[nome] = now - 120000 end end -- vale por 1 min
local reuneDesde, avisoReune = nil, 0
function Pala.naveReunindo()
  if not souLider() or not G.follow then reuneDesde = nil return false end
  if pendente() and Pala.noTemplo() then return true end -- organizando as duas naves
  if now - (Pala.dividiuEm or -1e9) < 6000 then return true end -- da tempo de os MCs novos aparecerem
  local pressa = Pala.cacaAtiva() -- alguem esta apanhando agora: nao espera mana nem buff, so quem esta a poucos passos
  local nome, motivo = faltando(10)
  if pressa and nome and (motivo == "recuperando" and ((vivo(nome) or {}).hp or 0) >= 50 or not motivo:find("bless") and reuneDesde and now - reuneDesde > 6000) then nome = nil end
  if not nome then
    nome, motivo = faltaParty()
    if nome and reuneDesde and now - reuneDesde > (pressa and 4000 or 40000) then nome = nil end -- nao deu: nao prende a nave por isso
  end
  if not nome then reuneDesde = nil return false end
  reuneDesde = reuneDesde or now
  if now - avisoReune > 15000 then
    avisoReune = now
    Pala.aviso("Esperando " .. nome .. ": " .. motivo .. ".", motivo:find("gold") and "perigo" or nil)
  end
  if not motivo:find("gold") and not motivo:find("bless") and now - reuneDesde > 150000 then -- nao volta: segue sem ele
    equipe[nome], reuneDesde = nil, nil
    if motivo == "recuperando" then semEspera[nome] = now end
    Pala.arquivo("piloto.txt", "nave: saiu sem " .. nome .. " (" .. motivo .. ")")
  end
  return true
end
local sumido, caiu = {}, nil
macro(1000, function()
  if not souLider() then equipe, mortesVistas, sumido = {}, {}, {} return end
  for _, nome in ipairs(G.membros or {}) do if vivo(nome) then equipe[nome] = now end end
  if not G.follow or not cfg.naveVolta or CaveBot.isOff() and not Pala.revidando() or Pala.indo() or Pala.voltando() or Pala.noTemplo() then sumido, caiu = {}, nil return end
  -- um caiu e o resto ainda briga: ninguem larga a briga por isso (antes o lider ia embora na hora e o outro ficava sozinho). Busca quem caiu quando ela acabar
  if caiu then
    if Pala.revidando() or Pala.pvpAtivo() then return end
    for _, s in ipairs(Pala.naveEstados()) do if s.pvp and not s.pz and (s.hp or 0) > 0 then return end end -- outro char meu ainda briga
    local nome = caiu
    caiu, sumido = nil, {}
    return Pala.voltarTemplo(nome .. " caiu, reagrupando a nave", "cave")
  end
  if now - (Pala.soltouMcs or -1e9) < 60000 then -- eu mandei os MCs sairem: nao e queda, a minha hunt continua
    sumido = {}
    for nome in pairs(equipe) do if not vivo(nome) then equipe[nome] = nil end end
    return
  end
  for nome in pairs(equipe) do
    if Pala.reforcoSai(nome) then sumido = {} return end
    local s = vivo(nome)
    local morreu = s and s.mortes and mortesVistas[nome] and s.mortes > mortesVistas[nome]
    if s and s.mortes then mortesVistas[nome] = s.mortes end
    local fora = not s or s.hp <= 0 or s.pos.z == 7 and perto(s.pos, { x = 2047, y = 2050, z = 7 }) <= 30
    sumido[nome] = fora and (sumido[nome] or now) or nil
    if morreu and Pala.medindo() then sumido = {} return Pala.medirFalhou("MORREU") end
    if morreu or sumido[nome] and now - sumido[nome] > (s and s.hp > 0 and 25000 or not s and 15000 or 6000) then
      sumido = {}
      if morreu or s and s.hp <= 0 then Pala.huntMatou(Pala.ultimoPk and now - Pala.ultimoPk.t < 180000 and Pala.ultimoPk.nome or nil) end -- mesma regra da sua morte: outra hunt por um tempo
      caiu = nome
      return
    end
  end
end)

-- lider: mantem a lista, manda os ajustes e espera quem ficou para tras
local esperando, desisti = {}, {}
macro(400, function()
  if not souLider() then return end
  local so = escolhidos()
  local lista, vistos = {}, {}
  if G.rede then -- o grupo vem pronto da aba PARTY
    for _, nome in ipairs(so) do local s = vivo(nome) if s then vistos[nome] = s end end
  else
  for k, v in pairs(ajustes()) do if G[k] ~= v then mudarGrupo(ajustes()) break end end
  if table.concat(so, ",") ~= table.concat(G.so or {}, ",") then mudarGrupo({ so = so }) end
  for _, f in ipairs(g_resources.listDirectoryFiles(D, false, false)) do
    local arq = f:match("^(char_.+)%.json$")
    local s = arq and arq ~= arqDe(EU) and ler(arq)
    if s and s.nome and vivo(s.nome) and table.contains(so, s.nome) then table.insert(lista, s.nome) vistos[s.nome] = s end
  end
  table.sort(lista)
  if table.concat(lista, ",") ~= table.concat(G.membros or {}, ",") then
    local tirei = false
    for _, nome in ipairs(G.membros or {}) do tirei = tirei or not table.contains(so, nome) end
    if tirei or #lista >= #(G.membros or {}) or now - (Pala.naveSumiu or now) > 15000 then Pala.naveSumiu = nil mudarGrupo({ membros = lista })
    else Pala.naveSumiu = Pala.naveSumiu or now end -- caiu por um instante: guarda o lugar dele
  else Pala.naveSumiu = nil end
  end
  if not cfg.naveEspera or not G.follow or CaveBot.isOff() or Pala.noTemplo() then return end
  if cfg.huntJeito == "correndo" then esperando, desisti = {}, {} return end -- CORRER: nao espera ninguem, os MCs que me alcancem
  for nome, s in pairs(vistos) do
    -- o lider agora corre sem parar: espera mais de perto, e tambem quem esta apanhando (vida abaixo de 50%)
    local longe = perto(pos(), s.pos) > math.min(cfg.naveEsperaDist, 6) or (s.hp or 100) > 0 and (s.hp or 100) < 50
    if not longe then esperando[nome], desisti[nome] = nil, nil
    elseif not desisti[nome] then
      esperando[nome] = esperando[nome] or now
      if now - esperando[nome] > 25000 then desisti[nome] = true Pala.aviso(nome .. " ficou para tras.", "perigo")
      else CaveBot.delay(1100) end
    end
  end
end)

-- ---------------------------------------------------------------- organizar as duas naves
local pediuTemplo, esperaVelhos = -1e9, nil
local function aplicarDivisao(d)
  local eraN, eraLider = cfg.naveN, G.on and G.lider or nil
  if d.on then
    if type(cfg.naveAntes) ~= "table" then cfg.naveAntes = { aceita = cfg.naveAceita, escolha = cfg.naveEscolha } end
    cfg.naveN = tonumber((d.de or {})[EU]) == 2 and 2 or 1
    cfg.naveAceita, cfg.naveEscolha, cfg.naveParouEm = true, {}, nil
  else -- volta a ser como era antes de dividir
    cfg.naveN = 1
    if type(cfg.naveAntes) == "table" then cfg.naveAceita, cfg.naveEscolha = cfg.naveAntes.aceita ~= false, type(cfg.naveAntes.escolha) == "table" and cfg.naveAntes.escolha or {} end
    cfg.naveAntes = nil
    if d.todos then cfg.naveAceita, cfg.naveEscolha, cfg.naveParouEm = true, {}, nil end
  end
  cfg.naveDivId, Pala.dividiuEm, esperaVelhos = d.id, now, nil
  Pala.redeAplicou()
  if d.rede and not d.de[EU] then -- fiquei fora das naves: sigo sozinho
    G = lerGrupo(arqGrupo()) or { on = false }
    Pala.naveTrocouArquivo()
    Pala.refresh("naveAceita")
    Pala.aviso("Este char ficou FORA das naves da party.")
    return saveConfig()
  end
  Pala.naveTrocouArquivo()
  local lider = d.on and (d.lider or {})[cfg.naveN] or nil
  local e = player:getShield()
  local mudei = d.on and lider ~= eraLider or eraN ~= cfg.naveN
  if mudei and e >= 3 and e <= 10 and not Pala.amigosParty() then g_game.partyLeave() end
  G = lerGrupo(arqGrupo()) or { on = false }
  if d.on and lider == EU then
    mudarGrupo(ajustes())
    mudarGrupo({ on = true, lider = EU, follow = true, ataque = true, membros = {}, so = escolhidos(), div = d.id })
    Pala.aviso("NAVE " .. cfg.naveN .. ": voce e o lider.", "ok")
  elseif d.on then
    if G.lider ~= lider then G = { on = false, id = "esperando" } end -- o lider novo ainda nao montou o grupo
    if CaveBot.isOn() then CaveBot.setOff() end
    cfg.querCacar = false
    Pala.aviso("NAVE " .. cfg.naveN .. ": vou com " .. tostring(lider) .. ".", "ok")
  elseif souLider() then mudarGrupo({ so = escolhidos(), div = d.id }) end
  Pala.refresh("naveAceita")
  Pala.arquivo("piloto.txt", "nave " .. cfg.naveN .. ", lider " .. tostring(lider or G.lider))
  saveConfig()
end
macro(500, function()
  local d = divisao()
  if not d or d.id == cfg.naveDivId or hppercent() <= 0 then return end
  if not cfg.naveDivId and not d.on then cfg.naveDivId = d.id return end
  if juncao() or Pala.revidando() then return end
  if Pala.noTemplo() or isInPz() and not Pala.cacando() then
    if souLider() and #(G.membros or {}) > 0 then -- leva os MCs ate o templo antes de soltar quem vai para a outra nave
      esperaVelhos = esperaVelhos or now
      for _, nome in ipairs(G.membros) do
        local s = vivo(nome)
        if s and (s.hp or 0) > 0 and not s.pz and not (Pala.noTemplo() and not Pala.meuChar(nome) and perto(pos(), s.pos) <= 20) and now - esperaVelhos < 45000 then return end
      end
    end
    return aplicarDivisao(d)
  end
  if Pala.naveMC() or Pala.voltando() or now - pediuTemplo < 20000 then return end -- MC vai junto com o lider
  pediuTemplo = now
  if Pala.indo() then Pala.cancelarIda() end
  if Pala.medindo() then Pala.medirParar("organizando as naves") end
  if Pala.cacando() or CaveBot.isOn() then Pala.voltarTemplo("organizar as naves", "cave")
  else Pala.aviso("NAVES: use !templo com este char para ele trocar de nave.", "perigo") end
end)
-- quem lidera: o EK vai na frente; sem ele o RP; depois o de maior level
local MANDA = { EK = 1, RP = 2, MS = 3, ED = 4 }
local function todosMeus()
  local l = { { nome = EU, voc = cfg.voc, lvl = lvl() } }
  for _, s in ipairs(conhecidos) do table.insert(l, { nome = s.nome, voc = s.voc, lvl = tonumber(s.lvl) or 0 }) end
  table.sort(l, function(a, b) local x, y = MANDA[a.voc] or 9, MANDA[b.voc] or 9 if x ~= y then return x < y end if a.lvl ~= b.lvl then return a.lvl > b.lvl end return a.nome < b.nome end)
  return l
end
-- de: nome -> 1 ou 2. Sem nada escolhido: EK com ED, RP com MS
function Pala.naveDividir(on, de, reforco, todos)
  local d = divisao() or {}
  local novo = { on = on == true, de = de or type(d.de) == "table" and d.de or nil, lider = {}, reforco = d.reforco == true, todos = not on and todos == true or nil }
  if reforco ~= nil then novo.reforco = reforco == true end
  if not novo.de then novo.de = {} for _, s in ipairs(todosMeus()) do novo.de[s.nome] = (s.voc == "RP" or s.voc == "MS") and 2 or 1 end end
  for _, s in ipairs(todosMeus()) do
    local n = novo.de[s.nome] == 2 and 2 or 1
    novo.de[s.nome] = n
    if not novo.lider[n] then novo.lider[n] = s.nome end
  end
  if novo.on and (not novo.lider[1] or not novo.lider[2]) then return Pala.aviso("Deixe pelo menos 1 char em cada nave.", "perigo") end
  novo.lider = { novo.lider[1] or "", novo.lider[2] or "" }
  novo.id = os.time() .. "_" .. math.random(1, 99999)
  escrever("divisao", novo)
  Pala.aviso(novo.on and "DUAS NAVES: todos ao templo para organizar." or "UMA NAVE: todos ao templo para juntar.", "ok")
  return true
end
function Pala.naveDivisao() return divisao(), pendente() end
function Pala.naveCadaUm(on)
  if on == nil then on = not Pala.naveSolo() end
  escrever("solo", { on = on == true, id = os.time() .. "_" .. math.random(1, 99999) })
  Pala.aviso(on and "CADA UM NA SUA: cada char vai para a propria missao ou task. No PvP vao todos." or "NAVE JUNTA: os MCs voltam a seguir o lider.", "ok")
end
macro(1000, function()
  local s = ler("solo")
  if Pala.questAtiva() or cfg.questId then return end
  if type(s) ~= "table" or s.id == cfg.soloId or hppercent() <= 0 then return end
  if not s.on and not cfg.soloAntes then cfg.soloId = s.id return end
  if Pala.revidando() or Pala.pvpAtivo() or Pala.bossando() or Pala.cacaAtiva() or Pala.recarregando or #Pala.teclasDeAndar() > 0 then return end -- acaba o que esta fazendo
  if s.on and G.on then return end -- o ciclo da nave ainda nao me soltou
  cfg.soloId = s.id
  if s.on then
    cfg.soloAntes = { modoTask = cfg.modoTask == true, autoCave = cfg.autoCave == true }
    cfg.modoTask, cfg.autoCave, cfg.afk, cfg.naveCacava = true, true, true, nil
    if g_game.isFollowing() then g_game.cancelFollow() end
    local e = player:getShield()
    if e >= 3 and e <= 10 and not isInFight() then g_game.partyLeave() end -- a party divide a exp de quem esta longe
    if Pala.escolherDeNovo then Pala.escolherDeNovo() end
    if not Pala.cacando() then
      cfg.querCacar = true
      if Pala.noTemplo() then Pala.iniciarIda("cada um na sua") else Pala.voltarTemplo("cada um na sua", "cave") end
    end
  else
    cfg.modoTask, cfg.autoCave, cfg.soloAntes = cfg.soloAntes.modoTask, cfg.soloAntes.autoCave, nil
  end
  for _, k in ipairs({ "modoTask", "autoCave", "afk" }) do Pala.refresh(k) end
  Pala.arquivo("piloto.txt", s.on and "cada um na sua: missao ou task propria" or "nave junta de novo")
  saveConfig()
end)
function Pala.naveTodos() return todosMeus() end

-- ---------------------------------------------------------------- login em grupo: funciona com o bot parado, na lista de chars
-- usa a conta que VOCE ja digitou em cada client; nenhuma senha e lida nem guardada aqui
local gb, raiz = modules.game_bot, modules.corelib
gb.naveLogin = gb.naveLogin or {}
local NL = gb.naveLogin
local ARQ = D .. "/ordem.json"
local function lerOrdem()
  local ok, o = pcall(function() return json.decode(g_resources.readFileContents(ARQ)) end)
  return ok and type(o) == "table" and o or nil
end
NL.visto = NL.visto or (lerOrdem() or {}).id or "-"
NL.logar = function()
  local so = escolhidos()
  if dividida() then so = {} for _, s in ipairs(conhecidos) do table.insert(so, s.nome) end end -- as duas naves
  mandar("logar", { so = so })
end
NL.passo = function()
  local o = g_resources.fileExists(ARQ) and lerOrdem()
  if o and o.id ~= NL.visto then
    NL.visto = o.id
    if o.acao == "logar" and os.time() - (o.hora or 0) <= 15 and cfg.naveAceita and (o.de == EU or not o.so or table.contains(o.so, EU)) then NL.ate, NL.prox = os.time() + 30, 0 end
  end
  if g_game.isOnline() then NL.ate = nil return end
  if not NL.ate or os.time() > NL.ate then return end
  local agora = raiz.g_clock.millis()
  if agora < (NL.prox or 0) then return end
  NL.prox = agora + 2500
  if g_settings.getBoolean("autoReconnect", true) and raiz.executeAutoReconnect then raiz.executeAutoReconnect() -- fecha o erro da tela e entra
  elseif raiz.CharacterList then raiz.CharacterList.doLogin() end
end
if not NL.rodando then
  NL.rodando = true
  local function ciclo()
    pcall(function() gb.naveLogin.passo() end)
    raiz.scheduleEvent(ciclo, 250)
  end
  ciclo()
  pcall(function() raiz.g_keyboard.bindKeyDown("Ctrl+Shift+L", function() gb.naveLogin.logar() end) end)
end

-- ---------------------------------------------------------------- pagina
Pala.usarAba("Nave")
Pala.titulo("Nave (seus MCs)", true)
local quadro = Pala.texto("")
local bLigar, bFollow, bAtaque
local function ligar()
  if Pala.naveSolo() then return Pala.naveCadaUm(false) end
  if souLider() then mudarGrupo({ on = false }) Pala.aviso("NAVE desligada.")
  else
    mudarGrupo(ajustes())
    mudarGrupo({ on = true, lider = EU, follow = true, ataque = true, membros = {}, so = escolhidos() })
    Pala.aviso("NAVE: voce e o lider!", "ok")
  end
end
local function soLigada(f) return function() if not G.on then return Pala.aviso("Ligue a nave primeiro.") end f() end end
local alternarFollow = soLigada(function() mudarGrupo({ follow = not G.follow }) Pala.aviso("Follow da nave " .. (G.follow and "LIGADO" or "desligado"), G.follow and "ok" or nil) end)
local alternarAtaque = soLigada(function() mudarGrupo({ ataque = not G.ataque }) Pala.aviso("Ataque da nave " .. (G.ataque and "LIGADO" or "desligado"), G.ataque and "ok" or nil) end)
local function soltarCombo(id)
  local t = type(id) == "number" and g_map.getCreatureById(id) or g_game.getAttackingCreature()
  if not t then return Pala.aviso("COMBO: marque um alvo primeiro.") end
  if Pala.naveOn() then mandar("combo", { alvo = t:getId() }) end
  if Pala.amigosCombo then Pala.amigosCombo(t:getId()) end
  Pala.redeCombo(t:getId())
  Pala.comboLocal(t:getId())
end
Pala.soltarCombo = soltarCombo
if cfg.comboSd == nil then cfg.comboSd = true end
bLigar = Pala.botao("SOU O LIDER", ligar)
bFollow = Pala.botao("Follow", alternarFollow)
bAtaque = Pala.botao("Ataque", alternarAtaque)
bLigar:setTooltip("Clique no char que voce vai controlar. Os outros entram sozinhos")
Pala.switch("naveAceita", "Este char participa", "Desligue no char que nao deve seguir nem atacar junto")

-- o PARAR TUDO tira o MC da nave: o lider chama todos de volta
-- vai cacar com a nave ligada: os MCs precisam seguir e bater. Para ir sozinho, desligue a nave
function Pala.naveSair()
  if not souLider() or G.follow and G.ataque then return end
  Pala.aviso("Follow e Ataque da nave estavam desligados: LIGUEI. Para ir sozinho, desligue a nave.", "ok")
  mudarGrupo({ follow = true, ataque = true })
end
-- ordem de fora: { tirar = {nomes}, por = {nomes}, follow =, ataque = }
function Pala.naveAjustar(o)
  for _, n in ipairs(o.tirar or {}) do cfg.naveEscolha[n] = false end
  for _, n in ipairs(o.por or {}) do cfg.naveEscolha[n] = true end
  if souLider() then mudarGrupo({ so = escolhidos(), follow = o.follow == nil and G.follow or o.follow == true, ataque = o.ataque == nil and G.ataque or o.ataque == true }) end
  saveConfig()
end
-- manual: voce clicou no nome ou no botao. Pelo CaveBot, so volta quem usou o PARAR TUDO ha pouco
function Pala.naveChamar(quem, manual)
  if souLider() then mandar("voltar", { so = quem or escolhidos(), manual = manual or nil }) end
end
Pala.botao("CHAMAR MCs DE VOLTA", soLigada(function()
  if not souLider() then return Pala.aviso("So o lider chama.") end
  local l = escolhidos()
  if #l == 0 then return Pala.aviso("Ligue em Quem entra os chars que voce quer trazer.") end
  Pala.naveChamar(l, true)
  Pala.aviso("Chamando: " .. table.concat(l, ", ") .. ".", "ok")
end)):setTooltip("Traz os chars que estao LIGADOS em Quem entra")

Pala.titulo("Duas naves", true)
local infoDiv = Pala.texto("")
local bSolo = Pala.botao("CADA UM NA SUA: DESLIGADO", function() Pala.naveCadaUm() end)
bSolo:setTooltip("Sem nave: cada char deste PC caca sozinho a propria missao diaria ou task. Quando um deles entra em PvP, os outros largam a hunt e vao ajudar")
macro(700, function()
  local t = "CADA UM NA SUA: " .. (Pala.naveSolo() and "LIGADO" or "DESLIGADO")
  if bSolo:getText() ~= t then bSolo:setText(t) bSolo:setColor(Pala.naveSolo() and "#7fe08a" or "#ffffff") end
end)
local bDividir = Pala.botao("DIVIDIR EM 2 NAVES", function() local d = divisao() Pala.naveDividir(not (d and d.on)) end)
local bTodos = Pala.botao("JUNTAR TODOS", function() Pala.naveDividir(false, nil, nil, true) end)
bTodos:setTooltip("Uma nave so com todos os seus chars, inclusive quem cacava sozinho. Se um PK atacar, lutam 3: 2 batem e 1 ajuda. O outro so sai de perto")
bDividir:setTooltip("Cada nave caca numa hunt. Todos passam no templo para trocar. Clique de novo para voltar a uma nave so")
local caixaDiv = setupUI([[
Panel
  layout:
    type: verticalBox
    fit-children: true
]])
local linhasDiv, feitasDiv, rascunho, clicouDiv = {}, nil, nil, nil
local VOCN = { EK = "Knight", RP = "Paladin", ED = "Druid", MS = "Sorcerer" }
local function qualNave(nome, voc)
  local d = divisao()
  local n = rascunho and rascunho[nome] or d and type(d.de) == "table" and d.de[nome]
  return n == 2 and 2 or n and 1 or (voc == "RP" or voc == "MS") and 2 or 1
end
local function pintarDiv()
  local todos, nomes = todosMeus(), {}
  for _, s in ipairs(todos) do table.insert(nomes, s.nome) end
  local chave = table.concat(nomes, ",")
  if chave ~= feitasDiv then
    feitasDiv = chave
    for _, w in pairs(linhasDiv) do w:destroy() end
    linhasDiv = {}
    for _, s in ipairs(todos) do
      local w = setupUI([[
TyrLinha
  height: 38
  text-align: topLeft
  text-offset: 9 5
  UIWidget
    id: quem
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.bottom: parent.bottom
    margin-left: 9
    margin-bottom: 4
    height: 14
    font: verdana-11px-antialised
    text-align: left
    phantom: true
  UIWidget
    id: qual
    anchors.right: parent.right
    anchors.top: parent.top
    margin-top: 5
    margin-right: 6
    width: 54
    height: 14
    font: verdana-11px-antialised
    text-align: right
    phantom: true
]], caixaDiv)
      w:setTooltip("Clique para mudar de nave. Com as duas naves ligadas, vale 4 segundos depois do ultimo clique")
      w.onClick = function()
        local novo = {}
        for _, x in ipairs(todosMeus()) do novo[x.nome] = qualNave(x.nome, x.voc) end
        novo[s.nome] = 3 - novo[s.nome]
        rascunho, clicouDiv = novo, now
        Pala.pintarDivisao()
      end
      linhasDiv[s.nome] = w
    end
  end
  local lideres = {}
  for _, s in ipairs(todos) do
    local w, n = linhasDiv[s.nome], qualNave(s.nome, s.voc)
    local manda = not lideres[n]
    lideres[n] = true
    if w:getText() ~= s.nome then w:setText(s.nome) end
    local t = (VOCN[s.voc] or "?") .. "  " .. s.lvl .. (manda and "  lider" or "")
    if w.quem:getText() ~= t then w.quem:setText(t) end
    if w.qual:getText() ~= "NAVE " .. n then w.qual:setText("NAVE " .. n) end
    w:setColor("#ffffff")
    w.quem:setColor("#e9c46a")
    w.qual:setColor(n == 1 and "#8fc7ff" or "#ffb86a")
  end
  local d = divisao()
  d = d and d.on and d or nil
  local t = pendente() and "Organizando: todos\nvao passar no templo" or d and "Ligado: 2 hunts\nao mesmo tempo" or "Desligado: uma nave so"
  if infoDiv:getText() ~= t then infoDiv:setText(t) end
  t = d and "VOLTAR A UMA NAVE SO" or "DIVIDIR EM 2 NAVES"
  if bDividir:getText() ~= t then bDividir:setText(t) end
  if clicouDiv and now - clicouDiv > 4000 then
    clicouDiv = nil
    if d then Pala.naveDividir(true, rascunho)
    else local x = divisao() or { on = false, id = "0" } x.de = rascunho escrever("divisao", x) if not cfg.naveDivId then cfg.naveDivId = x.id end end
    rascunho = nil
  end
end
Pala.pintarDivisao = pintarDiv
pintarDiv()
macro(1000, pintarDiv)

Pala.titulo("Quem entra na nave", true)
local contagem = Pala.texto("")
local caixa = setupUI([[
Panel
  layout:
    type: verticalBox
    fit-children: true
]])
local linhasChar, feitas = {}, nil
local comoVi = {} -- nome -> ultimo estado que vi: so mexo na escolha quando ele muda
local function tirarQuemSaiu()
  if not souLider() then return end
  for _, s in ipairs(conhecidos) do
    local on = online(s.nome)
    if on then
      local e = on.fora and on.fora ~= "parou" and "saiu" or "dentro"
      if e == "saiu" and not pendente() and now - (Pala.dividiuEm or -1e9) > 15000 and comoVi[s.nome] ~= "saiu" then cfg.naveEscolha[s.nome] = false end
      comoVi[s.nome] = e
    end
  end
end
local function pintarChars()
  tirarQuemSaiu()
  for nome, w in pairs(linhasChar) do
    local dentro, on = cfg.naveEscolha[nome] ~= false, online(nome)
    w.pino:setImageSource(Pala.img .. (dentro and "sw_on" or "sw_off"))
    local semShare = dentro and foraDoShare[nome]
    w:setColor(not on and "#6d6d76" or semShare and "#e0b050" or dentro and "#ffffff" or "#a9a9b5")
    local t = nome .. (semShare and "  sem shared " .. tostring(on and on.lvl or "") or on and "  " .. tostring(on.voc or "") .. " " .. tostring(on.lvl or "") or "  fora")
    if w:getText() ~= t then w:setText(t) end
  end
  local t = dividida() and #conhecidos > 0 and "Com 2 naves, escolha em\nDuas naves" or #conhecidos == 0 and "Abra os outros chars\ncom o ODIN ligado" or #escolhidos() .. " de " .. #conhecidos .. " selecionados"
  if contagem:getText() ~= t then contagem:setText(t) end
end
local function montarChars()
  local nomes = {}
  for _, s in ipairs(conhecidos) do table.insert(nomes, s.nome) end
  local chave = table.concat(nomes, ",")
  if chave ~= feitas then
    feitas = chave
    for _, w in pairs(linhasChar) do w:destroy() end
    linhasChar = {}
    for _, nome in ipairs(nomes) do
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
      w:setTooltip("Ligar traz este char para a nave. Desligar tira")
      w.onClick = function()
        cfg.naveEscolha[nome] = cfg.naveEscolha[nome] == false
        escolhidos()
        if cfg.naveEscolha[nome] and foraDoShare[nome] then
          Pala.aviso(nome .. " nao divide exp com a nave (level fora da faixa). Entra sozinho quando encaixar, ou desligue So quem divide exp.")
        elseif cfg.naveEscolha[nome] then schedule(700, function() Pala.naveChamar({ nome }, true) end) end -- o grupo precisa saber primeiro
        pintarChars()
      end
      linhasChar[nome] = w
    end
  end
  pintarChars()
end
Pala.botao("Selecionar todos", function() cfg.naveEscolha = {} pintarChars() end)
Pala.botao("Tirar todos", function() for _, s in ipairs(conhecidos) do cfg.naveEscolha[s.nome] = false end pintarChars() end)
montarChars()
macro(1000, montarChars)
Pala.titulo("Quantos MCs", true)
Pala.slider("naveQtdSegue", "Seguem: ate %d", 0, 20)
Pala.slider("naveQtdMonstro", "Batem em monstro: ate %d", 0, 20)
Pala.slider("naveQtdPlayer", "Batem em player: ate %d", 0, MAX_MC_PVP)
Pala.texto("Player: maximo 3\n(regra 13 do Primot)")

Pala.titulo("Comandos da nave", true)
Pala.botao("COMBO AGORA", soltarCombo):setTooltip("Cada clique: todos soltam SD ou Mega SD mais a magia especial no seu alvo, juntos")
Pala.switch("comboSd", "Combo sempre com SD", "Ligado: usa Mega SD ou SD sempre que tiver a runa. Desligado: escolhe entre a runa e a magia mais forte")
Pala.botao("LOGAR TODOS", function() NL.logar() end):setTooltip("Todos os clients que estao na lista de chars entram juntos. Fora do jogo: Ctrl+Shift+L")
Pala.botao("DESLOGAR MCS", soLigada(function() mandar("deslogar") end)):setTooltip("So os MCs saem, assim que o servidor deixar (fora de luta). O lider nunca sai")
Pala.botao("Formar party", soLigada(function() mandar("party") end)):setTooltip("O lider convida e os MCs aceitam sozinhos, com exp dividida")

Pala.titulo("Ajustes da nave")
Pala.slider("naveDist", "Distancia do lider: %d", 1, 5)
Pala.switch("naveFila", "Fila indiana", "Cada um segue o da frente, em vez de todos em cima do lider")
Pala.switch("naveMonstros", "Bater em monstro", "Sem alvo do lider, os MCs batem no monstro mais perto (ate 4 sqm)")
Pala.switch("naveSoShare", "So quem divide exp", "Deixa de fora da nave quem esta com level fora da faixa do shared. Quando o level encaixar, ele entra")
Pala.switch("naveEspera", "Lider espera a nave", "O CaveBot do lider para um pouco se alguem ficar para tras")
Pala.slider("naveEsperaDist", "Esperar a partir de %d sqm", 4, 15)
Pala.switch("naveVolta", "Reagrupar se alguem morrer", "O lider volta ao templo, espera todo mundo renascer e pegar bless, e a nave sai junta")
Pala.switch("naveArea", "Area junto da nave", "Testa com magia fraca. Se machucar um dos seus chars, para na hora e so solta sem ninguem dentro")
Pala.switch("naveForcar", "Area mesmo na nave", "Solta as gran mas mesmo acertando os seus chars. So com todos na party e com vida acima do limite")
Pala.slider("naveForcarHp", "Segurar se um tiver HP < %d%", 30, 95)
Pala.switch("naveParty", "Party automatica", "O lider convida e os MCs aceitam sozinhos. Sem party nao ha magia de area perto deles")
Pala.botao("Testar area de novo", function() area = {} testes = 0 escrever("area", { novo = os.time() }) Pala.aviso("Vou testar de novo.") end)

Pala.titulo("Teclas da nave", true)
Pala.tecla("teclaNaveLigar", "Nave", "Liga ou desliga, com este char de lider", ligar)
Pala.tecla("teclaNaveFollow", "Follow", nil, alternarFollow)
Pala.tecla("teclaNaveAtaque", "Ataque", nil, alternarAtaque)
Pala.tecla("teclaNaveCombo", "Combo", nil, soltarCombo)
Pala.tecla("teclaNaveSair", "Deslogar MCs", "O lider nunca sai", soLigada(function() mandar("deslogar") end))
Pala.tecla("teclaNaveLogar", "Logar todos", "Com este char em jogo. Na lista de chars use Ctrl+Shift+L", function() NL.logar() end)

macro(500, function()
  local l = {}
  if not G.on then l = { "Nave desligada" }
  else
    if dividida() then table.insert(l, juncao() and "AS DUAS NAVES JUNTAS" or "NAVE " .. cfg.naveN) end
    table.insert(l, souLider() and "VOCE E O LIDER" or "Lider: " .. tostring(G.lider))
    if #(G.membros or {}) == 0 then table.insert(l, "nenhum MC ainda") end
    for _, s in ipairs(conhecidos) do
      local on = online(s.nome)
      if on and on.fora and table.contains(G.so or {}, s.nome) then table.insert(l, s.nome .. ": PARADO") end
    end
    for i, nome in ipairs(membros()) do
      local s = vivo(nome)
      table.insert(l, i .. ". " .. nome .. (s and "  " .. s.hp .. "%" or "  FORA"))
      if s and s.semBless then table.insert(l, "    SEM GOLD p/ BLESS") end
      if s and s.sit and s.sit ~= "" then table.insert(l, "    " .. s.sit) end
    end
  end
  local t = table.concat(l, "\n")
  if quadro:getText() ~= t then quadro:setText(t) end
  local function b(w, on, texto) if w:getText() ~= texto then w:setText(texto) end Pala.pintar(w, on) end
  b(bLigar, souLider(), souLider() and "DESLIGAR NAVE" or "SOU O LIDER")
  b(bFollow, G.on and G.follow, "Follow " .. (G.follow and "ON" or "OFF"))
  b(bAtaque, G.on and G.ataque, "Ataque " .. (G.ataque and "ON" or "OFF"))
end)
Pala.usarAba("PVP") -- os modulos antigos que nao escolhem aba continuam caindo la
