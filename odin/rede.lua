-- REDE: chars de OUTRO computador entram na nave como se fossem clients deste.
-- A nave (nave.lua) conversa por arquivos. Aqui as leituras dela sao respondidas com o que se ve na tela e com o que chega pelo canal
-- da party ("odin E ...") e, entre naves de partys diferentes, por mensagem privada. Nao passa por servidor de fora.
-- Quem organiza e UM computador ("quem manda", escolhido e aceito pelos dois lados). O plano fica em nave/rede.json:
--   { on, meu = este PC manda, plano = { id, v, reforco, naves = { {lider, 2o, 3o}, {...} } }, confio = {nomes}, aj = ajustes deste PC }
-- LIMITE DO SERVIDOR: cada computador conta so os proprios chars: no maximo 3 no PvP e 2 batendo no mesmo player.
local EU = player:getName()
local ARQ = "/bot/" .. modules.game_bot.contentsPanel.config:getCurrentOption().text .. "/nave/rede.json"
local ARQ_PK = ARQ:sub(1, -6) .. "_pk.json"
local VALE = 16 * 3600 -- plano de ontem nao vale mais
local R, texto, lidoEm = {}, nil, -1e9
local viPlano, viEm = nil, -1e9
local function san(n) return (n:gsub("[^%w]", "_")) end
local function perto(a, b) return a and b and a.z == b.z and getDistanceBetween(a, b) or 999 end
local function copia(p) return { x = p.x, y = p.y, z = p.z } end

local function ler(ja)
  if not ja and now - lidoEm < 250 then return R end
  lidoEm = now
  local ok, s = pcall(function() return g_resources.fileExists(ARQ) and g_resources.readFileContents(ARQ) end)
  if ok and s and s ~= texto then
    local bom, t = pcall(json.decode, s)
    if bom and type(t) == "table" then texto, R = s, t end
  end
  local id = R.on and type(R.plano) == "table" and R.plano.id or nil
  if id ~= viPlano then viPlano, viEm = id, now end
  return R
end
local function gravar() lidoEm = now pcall(function() texto = json.encode(R) g_resources.writeFileContents(ARQ, texto) end) end
local function plano()
  ler()
  local p = R.on and R.plano
  if type(p) ~= "table" or type(p.naves) ~= "table" or os.time() - (tonumber(p.hora) or 0) > VALE then return end
  return p
end
function Pala.redeLigada() ler() return R.on == true end
function Pala.redePlano() return plano() end
local function naveDe(p, nome) for n, l in ipairs(p and p.naves or {}) do for i, x in ipairs(l) do if x == nome then return n, i end end end end
-- o plano que ESTE char ja esta usando: a troca so acontece no templo (nave.lua), ate la vale o anterior
local function usando()
  local p = plano()
  if p and cfg.naveDivId == "rede" .. p.id then return p end
  local a = cfg.redeAplicado
  if type(a) == "table" and a.id and cfg.naveDivId == "rede" .. a.id then return a end
end
function Pala.redeAplicada() return usando() ~= nil end
function Pala.redeAplicou()
  local p = plano()
  cfg.redeAplicado = p and { id = p.id, v = p.v, naves = p.naves, reforco = p.reforco } or nil
end
function Pala.redeMinhaNave() local p = usando() if p then return naveDe(p, EU) end end
local function dePara(p, nome) return p and naveDe(p, nome) ~= nil end
function Pala.redePlanoTem(nome) return type(nome) == "string" and (dePara(plano(), nome) or dePara(usando(), nome)) or false end
function Pala.redeTem(nome) -- esta num dos planos, ou e de um PC ligado pelo socorro: nunca vira alvo
  return type(nome) == "string" and (Pala.redePlanoTem(nome) or Pala.socorroTem(nome)) or false
end

-- ---------------------------------------------------------------- estado de quem esta em outro computador
local E = {} -- nome -> estado, com os mesmos campos que um client daqui escreveria
Pala.redeEstados = E
local function novo(nome)
  local e = E[nome]
  if not e then e = { nome = nome, trans = {}, ras = {}, rn = 0, ouvi = -1e9, vi = -1e9, hp = 100, cerco = { r = { mw = 0, wg = 0, pa = 0 }, j = {}, p = 0, b = 0 } } E[nome] = e end
  return e
end
Pala.redeNovo = novo
local function andou(e, p) -- rastro: um ponto a cada 6 sqm, para quem ficou longe
  e.pos = copia(p)
  local u = e.ras[#e.ras]
  if u and u.z == p.z and perto(u, p) < 6 then return end
  e.rn = e.rn + 1
  table.insert(e.ras, { x = p.x, y = p.y, z = p.z, n = e.rn })
  if #e.ras > 18 then table.remove(e.ras, 1) end
end
local function olhar(nome)
  local e = E[nome]
  if e and now - (e.li or -1e9) < 40 then return e end
  local c = getPlayerByName(nome)
  local p = c and c:getPosition()
  if not e then if not p then return end e = novo(nome) end
  e.li = now
  if p then
    local u = e.visto
    if not u or u.x ~= p.x or u.y ~= p.y or u.z ~= p.z then
      local reto = u and u.z == p.z and math.max(math.abs(p.x - u.x), math.abs(p.y - u.y)) <= 3
      e.rumo = reto and { x = p.x > u.x and 1 or p.x < u.x and -1 or 0, y = p.y > u.y and 1 or p.y < u.y and -1 or 0 } or nil
      e.visto, e.andouEm = copia(p), now
    end
    andou(e, p)
    e.vi, e.hp = now, c:getHealthPercent()
    if now - e.ouvi > 45000 then e.pz, e.luta, e.mp = nil, nil, nil end
  end
  -- QUEST: ele correu para fora da minha tela e a posicao por mensagem so vem de 2 em 2 s. Ate la sigo na direcao em que ele ia, em vez de parar
  if not p and e.rumo and Pala.questAtiva() and now - e.vi < 3000 and e.vi - e.andouEm < 700 and e.ouvi < e.vi and e.visto and e.visto.z == posz() then
    local k = math.min(8, 1 + math.floor((now - e.vi) / 180))
    e.pos = { x = e.visto.x + e.rumo.x * k, y = e.visto.y + e.rumo.y * k, z = e.visto.z }
  end
  -- alvo que ele marcou: so vale player com caveira, a nao ser que voce tenha liberado
  e.alvo = nil
  if e.alvoId and now - e.alvoEm < 20000 then
    local a = g_map.getCreatureById(e.alvoId)
    if a and a:isPlayer() and not Pala.aliado(a) and (cfg.amigoSemCaveira or Pala.comCaveira(a)) then e.alvo = { id = e.alvoId, nome = a:getName(), player = true } end
  end
  if e.pk and now > (e.pkAte or 0) then e.pk, e.foco, e.pkV, e.pvp = nil, nil, nil, nil end
  if e.pkV then e.pkV.idade = now - e.pkEm end
  if e.cave and now - (e.caveEm or -1e9) > 120000 then e.cave = nil end
  e.cerco.r.mw, e.cerco.r.pa, e.cerco.r.pr = e.mw or 0, e.pa or 0, (e.pa or 0) > 0 or nil
  return e
end
local function vistoEm(e) return (now - e.vi < 2500 or now - e.ouvi < 25000) and now or math.max(e.vi, e.ouvi) end
-- nomes de fora que interessam: "nome_do_arquivo" -> nome
local mapa, mapaEm = {}, -1e9
local function deFora(arq)
  if now - mapaEm > 500 then
    mapa, mapaEm = {}, now
    for _, p in ipairs({ plano() or {}, usando() or {} }) do
      for _, l in ipairs(p.naves or {}) do for _, n in ipairs(l) do if not Pala.meuChar(n) then mapa[san(n)] = n end end end
    end
  end
  return mapa[arq]
end
function Pala.redeZerar() mapaEm, lidoEm = -1e9, -1e9 end

-- o grupo de uma nave do plano, no mesmo formato de nave/grupo.json. Todo client faz a mesma conta e chega no mesmo grupo
local guardado = {}
local function grupo(n)
  local p = usando()
  local l = p and p.naves[n]
  local aj = R.aj and R.aj.id == (p and p.id) and R.aj["n" .. n] or {}
  local chave = p and (p.id .. ":" .. n .. ":" .. tostring(aj.v or 0) .. ":" .. #(l or {})) or ""
  if guardado[n] and guardado[n].chave == chave then return guardado[n].g end
  local g = { on = false, rede = true, id = "rede" .. chave }
  if l and #l > 0 then
    local m, so = {}, {}
    for i = 2, #l do m[#m + 1], so[#so + 1] = l[i], l[i] end
    g = { on = true, rede = true, id = "rede" .. chave, div = "rede" .. p.id, lider = l[1], membros = m, so = so, fila = true, dist = 1, monstros = true,
      follow = aj.follow ~= false, ataque = aj.ataque ~= false, batem = type(aj.batem) == "table" and aj.batem or nil, qSegue = 20, qMonstro = 20, qPlayer = 3 }
  end
  guardado[n] = { chave = chave, g = g }
  return g
end
-- resposta para as leituras da nave. nil = nao e comigo, le o arquivo normal
function Pala.redeLer(nome)
  if nome == "grupo" or nome == "grupo2" then
    if usando() then return grupo(nome == "grupo2" and 2 or 1), now end
    return
  end
  if nome == "divisao" then
    local p = plano()
    if p then
      if cfg.naveDivId ~= "rede" .. p.id and now - viEm < 5000 then -- da tempo de a mensagem chegar em todos antes de alguem trocar de party
        if usando() then p = usando() else return end
      end
      local d = { on = true, rede = true, id = "rede" .. p.id, de = {}, lider = { (p.naves[1] or {})[1] or "", (p.naves[2] or {})[1] or "" }, reforco = p.reforco == true }
      for n, l in ipairs(p.naves) do for _, x in ipairs(l) do d.de[x] = n end end
      return d, now
    end
    if type(cfg.naveDivId) == "string" and cfg.naveDivId:find("^rede") then return { on = false, id = "sem" .. cfg.naveDivId, de = {}, lider = {} }, now end -- desligou: volta para a nave daqui
    return
  end
  local tipo, arq = nome:match("^(%a+)_(.+)$")
  if tipo ~= "char" and tipo ~= "on" then return end
  local quem = deFora(arq)
  if not quem then return end
  local e = olhar(quem)
  if not e or not e.pos then return false, -1e9 end
  return e, vistoEm(e)
end
-- o que a nave tentaria gravar. true = ja cuidei
function Pala.redeEscrever(nome, t)
  if nome == "divisao" then
    if t.rede then -- so o botao do reforco
      local p = plano()
      if not p then return true end
      if not R.meu then Pala.aviso("Quem organiza as naves e o amigo que manda.") return true end
      p.reforco, p.v = t.reforco == true, (tonumber(p.v) or 0) + 1
      gravar()
      Pala.redeEnviar()
      return true
    end
    if plano() then Pala.aviso("As naves estao na aba PARTY. Mude por la.") return true end
    return
  end
  if nome ~= "grupo" and nome ~= "grupo2" or not usando() then return end
  local n = nome == "grupo2" and 2 or 1
  ler(true)
  local id = usando().id
  if type(R.aj) ~= "table" or R.aj.id ~= id then R.aj = { id = id, n1 = { v = 0 }, n2 = { v = 0 } } end
  local a = R.aj["n" .. n]
  if type(a) ~= "table" then a = { v = 0 } R.aj["n" .. n] = a end
  local b = table.concat(t.batem or {}, ",")
  if a.follow ~= t.follow or a.ataque ~= t.ataque or table.concat(a.batem or {}, ",") ~= b then
    a.follow, a.ataque, a.batem, a.v = t.follow, t.ataque, t.batem, (tonumber(a.v) or 0) + 1
    gravar()
  end
  guardado[n] = nil -- a nave mexeu na copia dela: monta de novo
  return true
end

-- ---------------------------------------------------------------- mandar
local function mandar(tipo, t, op) if Pala.partyMandar then Pala.partyMandar(tipo, t, op) end end
local function minha() -- a nave em que eu estou agora, e se tem gente de outro PC nela
  local p = usando()
  local n, i = naveDe(p, EU)
  if not n then return end
  local fora, depois, vejo = false, false, true
  for k, x in ipairs(p.naves[n]) do
    if x ~= EU and not Pala.meuChar(x) then
      fora = true
      if k > i then depois = true end
      if not getPlayerByName(x) then vejo = false end
    end
  end
  return n, i, fora, depois, vejo
end
local antes = { t = -1e9, flags = "", mortes = 0 }
local ultT, ultimas = nil, {}
local function aqui() local p = pos() return "|@" .. p.x .. "," .. p.y .. "," .. p.z end
macro(250, function()
  local n, i, fora, _, vejo = minha()
  if not n or not fora then return end
  local p = pos()
  local flags = (isInPz() and "z" or "") .. (isInFight() and "l" or "") .. (Pala.voltando() and "v" or "") .. (Pala.semBless and "s" or "") .. (hppercent() <= 0 and "m" or "") .. "."
  local passou = now - antes.t
  local mudou = flags ~= antes.flags or (Pala.naveMortes or 0) ~= antes.mortes
  local longe = not antes.p or antes.p.z ~= p.z or getDistanceBetween(antes.p, p) >= 6
  if mudou and passou >= 2500 or not vejo and longe and passou >= ((i == 1 or Pala.questAtiva()) and 2000 or 3500) or passou >= (vejo and 20000 or Pala.questAtiva() and 5000 or 8000) then
    antes = { t = now, flags = flags, mortes = Pala.naveMortes or 0, p = copia(p) }
    -- quest: a passagem repetida vai JUNTO com a posicao, no lugar dela. Em mensagens separadas a repeticao gastava a cota e a posicao do lider atrasava 10 s
    if ultT and not vejo and Pala.questAtiva() and ultT.vezes < 3 and now - ultT.t0 < 25000 and not flags:find("m") then
      ultT.vezes = ultT.vezes + 1
      return mandar("T", ultT.m .. aqui(), { ttl = 6000 })
    end
    mandar("E", p.x .. "," .. p.y .. "," .. p.z .. " " .. hppercent() .. " " .. manapercent() .. " " .. antes.mortes .. " " .. flags)
  end
  if ultT and not vejo and not Pala.questAtiva() and ultT.vezes < 2 and now - ultT.t > 6000 then ultT.vezes, ultT.t = ultT.vezes + 1, now mandar("T", ultT.m, { ttl = 15000 }) end -- repete: se a primeira se perdeu, quem me segue ficaria para tras
end)
-- passei por escada, buraco, portal ou comando: quem vem atras precisa repetir
function Pala.redePassei(t)
  local n, _, fora, depois = minha()
  if not n or not fora or not depois then return end
  local function q(p) return p.x .. "," .. p.y .. "," .. p.z end
  local uso = t.uso and t.uso.pos and (t.uso.id .. "," .. q(t.uso.pos) .. "," .. (t.uso.com and 1 or 0)) or "-"
  local m = t.n .. ";" .. q(t.de) .. ";" .. q(t.para) .. ";" .. t.dir .. ";" .. (t.pz and 1 or 0) .. (t.pzPara and 1 or 0) .. ";" .. uso .. ";" .. (t.fala or "-")
  -- subiu uma escada e logo desceu outra: as passagens chegavam fora de ordem, uma por mensagem, e quem vinha atras voltava. Agora vao juntas, a mais nova primeiro
  table.insert(ultimas, 1, { m = m, t = now })
  while #ultimas > 4 or #ultimas > 1 and now - ultimas[#ultimas].t > 60000 do table.remove(ultimas) end
  m = ultimas[1].m
  for k = 2, #ultimas do if #m + #ultimas[k].m < 215 then m = m .. "|" .. ultimas[k].m end end
  ultT = { m = m, t = now, t0 = now, vezes = 0 }
  mandar("T", m .. aqui(), { ttl = 20000, urgente = true }) -- 30/12: no fim da fila de mensagens, cada teleporte da quest custava 20 s para quem estava em outro PC
end
-- abri uma porta: quem vem atras em outro PC abre a mesma
function Pala.redePorta(p)
  local n, _, fora, depois = minha()
  if n and fora and depois then mandar("D", p.x .. "," .. p.y .. "," .. p.z, { sempre = true, ttl = 15000, urgente = true }) end
end
-- lider: alvo e hunt
local alvoDito, caveDita, caveEm = 0, nil, -1e9
macro(150, function()
  local n, i, fora = minha()
  if not n or i ~= 1 or not fora then alvoDito = 0 return end
  local t = Pala.alvoMarcado and Pala.alvoMarcado() or g_game.getAttackingCreature()
  local id = t and t:isPlayer() and not Pala.aliado(t) and t:getId() or 0
  if id ~= alvoDito then alvoDito = id mandar("A", tostring(id), { urgente = true }) end
  local h = CaveBot.isOn() and storage._configs.cavebot_configs.selected or nil
  if h and (h ~= caveDita or now - caveEm > 45000) then caveDita, caveEm = h, now mandar("H", h) end
end)
-- lider: em quem a nave esta revidando. Quem esta em outro PC so entra na briga (MW, trapa, chute, golpe junto) sabendo disto
local focoDito, focoEm = nil, -1e9
macro(200, function()
  local n, i, fora = minha()
  if not n or i ~= 1 or not fora then focoDito = nil return end
  local f = hppercent() > 0 and Pala.focoPk() or nil
  if f ~= focoDito or f and now - focoEm > 5000 then
    focoDito, focoEm = f, now
    local c = f and getPlayerByName(f)
    local o = c and c:getPosition()
    mandar("F", f and f .. (o and ";" .. o.x .. "," .. o.y .. "," .. o.z or "") or "-", { urgente = true })
  end
end)
function Pala.redeCombo(id) local n, _, fora = minha() if n and fora then mandar("C", tostring(id), { urgente = true }) end end

-- PK em cima da minha nave: chama a outra, se o lider dela e de outro PC (quando e daqui, o arquivo da nave ja resolve)
local chamou, ajudeiEm = -1e9, -1e9
macro(1000, function()
  local p = usando()
  local rf = Pala.reforcoAtual()
  if rf and rf.para and table.contains(rf.vem or {}, EU) then ajudeiEm = now end
  if now - ajudeiEm < 25000 then return end -- acabei de ajudar: o resto desta briga nao e um pedido de socorro, senao uma nave chama a outra sem parar
  local n, i = naveDe(p, EU)
  if n and i ~= 1 then -- o lider caiu: quem chama e o primeiro vivo depois dele
    i = 1
    for _, x in ipairs(p.naves[n]) do if x == EU then break end local s = Pala.naveVivo(x) if s and (s.hp or 0) > 0 then i = 2 break end end
  end
  if not n or i ~= 1 or not p.reforco or now - chamou < 4000 or hppercent() <= 0 or isInPz() then return end
  local outro = (p.naves[3 - n] or {})[1]
  if not outro or Pala.meuChar(outro) or Pala.reforcoAtual() then return end -- ja estou ajudando ou ja vieram: nao chama de volta
  local pk = Pala.pvpAtivo()
  local onde
  for _, s in ipairs(Pala.naveEstados()) do if not pk and (s.foco or s.pvp or s.pk) and not s.pz then pk, onde = s.foco or s.pvp or s.pk, s.pos end end
  if not pk or Pala.redeTem(pk) then return end
  local o, v = getPlayerByName(pk), Pala.pkVisto and Pala.pkVisto() or nil
  local q = o and o:getPosition() or v and v.nome == pk and v.idade < 8000 and { x = v.x, y = v.y, z = v.z } or nil
  if not q and isInFight() then q = onde or pos() end -- nao vejo, mas ainda estou em luta: vem ate mim
  if not q then return end -- ele ja foi embora: ninguem precisa vir
  chamou = now
  local h = Pala.naveHunt(EU) or Pala.huntAqui() or "-"
  mandar("R", pk .. ";" .. pos().x .. "," .. pos().y .. "," .. pos().z .. ";" .. q.x .. "," .. q.y .. "," .. q.z .. ";" .. hppercent() .. ";" .. h, { para = outro, urgente = true })
end)

-- ---------------------------------------------------------------- o plano: quem vai em qual nave
local function escreve(p)
  if not p then return end
  local l = {}
  for n = 1, 2 do l[n] = table.concat(p.naves[n] or {}, ",") end
  return p.id .. ";" .. (p.v or 0) .. ";" .. (p.reforco and 1 or 0) .. ";" .. l[1] .. ";" .. l[2]
end
local function lerPlano(s)
  local id, v, r, a, b = s:match("^(%d+);(%d+);([01]);([^;]*);([^;]*)$")
  if not id then return end
  local p, vistos, n = { id = id, v = tonumber(v), reforco = r == "1", naves = { {}, {} }, hora = os.time() }, {}, 0
  for k, t in ipairs({ a, b }) do
    for x in t:gmatch("[^,]+") do
      if #x > 30 or not x:find("^%a[%a%s'%-%.]*$") or vistos[x] or n >= 16 then return end
      vistos[x], n = true, n + 1
      table.insert(p.naves[k], x)
    end
  end
  return p
end
-- manda o plano: no canal da minha party, e em particular para o lider de nave que esta em outra
function Pala.redeEnviar(velho)
  local m = R.on and R.plano and escreve(R.plano) or R.meu and "0;" .. os.time() .. ";0;;" or nil
  if not m then return end
  mandar("N", m, { sempre = true, ttl = 20000 })
  local foi = {}
  for _, p in ipairs({ velho or {}, R.plano or {}, usando() or {} }) do
    for _, l in ipairs(p.naves or {}) do for _, x in ipairs(l) do
      local c = getPlayerByName(x)
      if not foi[x] and not Pala.meuChar(x) and not (c and c:isPartyMember()) then foi[x] = true mandar("N", m, { para = x, sempre = true, ttl = 20000 }) end
    end end
  end
end
function Pala.redeMandarPara(nome) local m = R.on and R.plano and escreve(R.plano) if m then mandar("N", m, { para = nome, sempre = true, ttl = 20000 }) end end
local enviado, enviadoEm = nil, -1e9
macro(1000, function() -- os lideres repassam para a propria party, e quem manda repete de vez em quando para quem chegou depois
  local n, i, fora = minha()
  local p = plano()
  if not n or i ~= 1 or not fora or not p then return end
  local chave = p.id .. ":" .. (p.v or 0)
  if chave ~= enviado or R.meu and now - enviadoEm > 60000 then enviado, enviadoEm = chave, now mandar("N", escreve(p), { sempre = true, ttl = 20000 }) end
end)
-- quem manda (este PC) definiu as naves
function Pala.redeDefinir(naves, reforco)
  ler(true)
  local velho = R.plano
  local n = 0
  for _, l in ipairs(naves) do n = n + #l end
  if n == 0 then return Pala.aviso("Coloque alguem numa nave primeiro.", "perigo") end
  if #naves[1] == 0 then naves = { naves[2], {} } end
  if reforco == nil then reforco = velho and velho.reforco == true end
  R.on, R.meu, R.auto = true, true, nil
  R.plano = { id = tostring(math.max(os.time(), (tonumber(velho and velho.id) or 0) + 1)), v = 0, reforco = reforco, naves = naves, hora = os.time() }
  gravar()
  Pala.redeZerar()
  Pala.redeEnviar(velho)
  return true
end
function Pala.redeDesligar()
  ler(true)
  local velho = R.plano
  R.on = false
  gravar()
  Pala.redeZerar()
  if R.meu then Pala.redeEnviar(velho) end
  R.meu = nil
  gravar()
end

-- ---------------------------------------------------------------- confianca: so obedece quem VOCE escolheu em "quem manda"
local dizChars = {} -- nome -> os outros chars que ele disse ter
Pala.redePedido = nil -- alguem da party quer organizar e ainda nao foi aceito
local function confia(nome)
  if Pala.questConfia(nome) then return true end
  local m = Pala.quemManda and Pala.quemManda()
  if not m then return false end
  if m:lower() == nome:lower() then return true end
  for _, x in ipairs(R.confio or {}) do if x == nome then return true end end
  return false
end
function Pala.redeAceitar(nome)
  if not Pala.ehAmigo(nome) and not Pala.porNaLista("amigos", nome) then return end
  Pala.porQuemManda(nome)
  ler(true)
  R.meu, R.confio = nil, dizChars[nome:lower()] or {}
  gravar()
  Pala.redePedido = nil
  cfg.amigos = true
  Pala.refresh("amigos")
  Pala.aviso(nome .. " organiza as naves. Para sair, aba PARTY, SAIR.", "ok")
end
local function receberPlano(nome, s)
  if R.meu and not confia(nome) then return end
  local fim = s:match("^0;(%d+);")
  local p = not fim and lerPlano(s)
  if not fim and not p then return end
  if not confia(nome) then
    if p and naveDe(p, EU) then Pala.redePedido = { nome = nome, t = now, m = s } end
    return
  end
  ler(true)
  if fim then
    if R.on and not R.meu and tonumber(fim) >= (tonumber(R.plano and R.plano.id) or 0) then R.on = false gravar() Pala.redeZerar() Pala.aviso("NAVES: o amigo desligou.") end
    return
  end
  local a = R.plano
  if a and R.on and (tonumber(p.id) < tonumber(a.id) or p.id == a.id and p.v <= (tonumber(a.v) or 0)) then return end
  if R.saiu and R.saiu == p.id then return end -- voce clicou em SAIR deste plano
  R.on, R.meu, R.plano, R.saiu = true, nil, p, nil
  gravar()
  Pala.redeZerar()
end
function Pala.redeSair()
  ler(true)
  R.saiu, R.on = R.plano and R.plano.id or nil, false
  gravar()
  Pala.redeZerar()
end

-- ---------------------------------------------------------------- ouvir
local function p3(s) local x, y, z = s:match("^(%d+),(%d+),(%d+)$") return x and { x = tonumber(x), y = tonumber(y), z = tonumber(z) } or nil end
local function ouvir(nome, tipo, s, privado)
  if tipo == "N" and s:sub(1, 2) == "0;" then Pala.questPlanoFim(nome) end
  if tipo == "N" then return receberPlano(nome, s) end
  if tipo == "K" then return Pala.colaOuvir(nome, s) end
  if tipo == "Q" then return privado and Pala.questOuvir(nome, s) end
  if tipo == "L" then return privado and Pala.diarioOuvir(nome, s) end
  if tipo == "B" then return privado and Pala.cofreOuvir(nome, s) end
  if tipo == "V" or tipo == "X" then return privado and Pala.socorroOuvir(tipo, nome, s) end
  if tipo == "M" then -- os chars de quem manda: qualquer um deles pode repassar o plano
    local m = Pala.quemManda and Pala.quemManda()
    local l = {}
    for x in s:gmatch("[^,]+") do if #x <= 30 and #l < 8 then l[#l + 1] = x end end
    dizChars[nome:lower()] = l
    if m and m:lower() == nome:lower() then
      ler(true)
      if table.concat(l, ",") ~= table.concat(R.confio or {}, ",") then R.confio = l gravar() end
    end
    return
  end
  if tipo == "O" then
    local voc, l, mw, pa = s:match("^(%u%u) (%d+) ([01]) ([01])$")
    if voc then local e = novo(nome) e.voc, e.lvl, e.mw, e.pa, e.odin, e.ouviO = voc, tonumber(l), tonumber(mw), tonumber(pa), true, now end
    return
  end
  if not Pala.redePlanoTem(nome) then return end -- daqui para baixo, so de quem esta nas minhas naves
  local e = novo(nome)
  if tipo == "E" then
    local q, hp, mp, m, f = s:match("^(%S+) (%d+) (%d+) (%d+) (%S+)$")
    local p = q and p3(q)
    if not p then return end
    e.ouvi = now
    if now - e.vi > 300 then andou(e, p) e.hp = tonumber(hp) end -- na tela vale o que eu vejo
    e.mp, e.mortes = tonumber(mp), tonumber(m)
    e.pz, e.luta, e.volta, e.semBless = f:find("z") ~= nil, f:find("l") ~= nil, f:find("v") and true or nil, f:find("s") and true or nil
    if f:find("m") then e.hp = 0 end
  elseif tipo == "T" and s:find("|", 1, true) then
    local l, q = {}, nil
    for x in s:gmatch("[^|]+") do if x:sub(1, 1) == "@" then q = p3(x:sub(2)) else table.insert(l, 1, x) end end
    for i, x in ipairs(l) do if i <= 4 then ouvir(nome, "T", x, privado) end end -- da mais velha para a mais nova
    if q then e.ouvi = now if now - e.vi > 300 then andou(e, q) end end
  elseif tipo == "T" then
    local n, de, para, dir, z, uso, fala = s:match("^(%d+);([%d,]+);([%d,]+);(%d+);(%d%d);([^;]+);(.+)$")
    de, para = de and p3(de), para and p3(para)
    if not de or not para then return end
    n = tonumber(n)
    e.ouvi = now
    for _, t in ipairs(e.trans) do if t.n == n then return end end
    local id, ux, uy, uz, com = uso:match("^(%d+),(%d+),(%d+),(%d+),([01])$")
    if fala:sub(1, 1) == "!" and not fala:lower():find("^!templo") then fala = "-" end -- nenhum outro comando e repetido por ordem de fora
    if fala ~= "-" and fala:sub(1, 1) ~= "!" and not fala:lower():find("^exani") then fala = "-" end
    local novaMesmo = #e.trans == 0 or n > e.trans[#e.trans].n
    table.insert(e.trans, { n = n, de = de, para = para, dir = math.min(7, tonumber(dir)), pz = z:sub(1, 1) == "1" or nil, pzPara = z:sub(2, 2) == "1",
      uso = id and { id = tonumber(id), pos = { x = tonumber(ux), y = tonumber(uy), z = tonumber(uz) }, com = com == "1" or nil } or nil, fala = fala ~= "-" and fala or nil })
    table.sort(e.trans, function(a, b) return a.n < b.n end)
    if #e.trans > 15 then table.remove(e.trans, 1) end
    if novaMesmo and now - e.vi > 300 then andou(e, para) end -- uma antiga que chegou atrasada nao diz onde ele esta agora
  elseif tipo == "D" then
    local q = p3(s)
    if not q then return end
    e.ouvi, e.portas = now, e.portas or {}
    table.insert(e.portas, q)
    if #e.portas > 6 then table.remove(e.portas, 1) end
  elseif tipo == "A" then e.ouvi, e.alvoId, e.alvoEm = now, tonumber(s) or 0, now if e.alvoId == 0 then e.alvoId = nil end
  elseif tipo == "H" then if #s <= 40 and cfg.rotas and cfg.rotas[s] then e.ouvi, e.cave, e.caveEm = now, s, now end
  elseif tipo == "C" then
    local id = tonumber(s)
    local G = Pala.naveGrupo()
    local c = id and G and G.lider == nome and g_map.getCreatureById(id)
    if c and (not c:isPlayer() or cfg.amigoSemCaveira or Pala.comCaveira(c)) and not Pala.aliado(c) then Pala.comboLocal(id) end
  elseif tipo == "P" then
    if #s <= 40 and not Pala.redeTem(s) then e.pk, e.pkAte = s, now + 15000 end
  elseif tipo == "F" then
    if s == "-" then e.foco, e.pk, e.pkV, e.pvp = nil, nil, nil, nil return end
    local f, q = s:match("^([^;]+);?([%d,]*)$")
    if not f or #f > 40 or Pala.redeTem(f) or Pala.protegido(f) then return end
    q = p3(q)
    e.ouvi, e.foco, e.pk, e.pkAte, e.pkEm = now, f, f, now + 11000, now
    e.pvp = f
    e.pkV = q and { nome = f, x = q.x, y = q.y, z = q.z, dx = 0, dy = 0, idade = 0 } or nil
  elseif tipo == "R" and privado then -- a outra nave esta apanhando
    local pk, a, b, hp, h = s:match("^([^;]+);([%d,]+);([%d,]+);(%d+);(.+)$")
    a, b = a and p3(a), b and p3(b)
    if not a or not b or #pk > 40 or Pala.redeTem(pk) then return end
    e.ouvi, e.hp, e.luta, e.pz, e.foco, e.pk, e.pkAte, e.pkEm = now, tonumber(hp), true, false, pk, pk, now + 9000, now
    e.pkV = { nome = pk, x = b.x, y = b.y, z = b.z, dx = 0, dy = 0, idade = 0 }
    if now - e.vi > 300 then andou(e, a) end
    if cfg.rotas and cfg.rotas[h] then e.cave, e.caveEm = h, now end
    if privado ~= "arquivo" then pcall(function() g_resources.writeFileContents(ARQ_PK, json.encode({ de = nome, m = s, hora = os.time(), id = os.time() .. "_" .. math.random(1, 9999) })) end) end -- so um char recebe a mensagem privada: conta para os outros daqui
  end
end
local pkId
macro(500, function()
  if not Pala.redeAplicada() then return end
  local ok, t = pcall(function() return g_resources.fileExists(ARQ_PK) and json.decode(g_resources.readFileContents(ARQ_PK)) end)
  if not ok or type(t) ~= "table" or t.id == pkId then return end
  pkId = t.id
  if os.time() - (tonumber(t.hora) or 0) <= 4 and type(t.m) == "string" and type(t.de) == "string" then ouvir(t.de, "R", t.m, "arquivo") end
end)
onTalk(function(nome, _, modo, t, canal)
  if nome == EU or type(t) ~= "string" then return end
  local tipo, resto = t:match("^odin (%u) (.+)$")
  if not tipo or Pala.meuChar(nome) then return end
  local privado = modo == 4
  if not privado and (not Pala.partyCanal or canal ~= Pala.partyCanal()) then return end
  if not cfg.amigos and not Pala.redeLigada() then return end
  ouvir(nome, tipo, resto, privado)
end)
Pala.redeOuvir = ouvir -- testes

-- as mensagens "odin ..." ficam fora do chat (nada e mudado nos arquivos do client: vale so enquanto ele esta aberto)
pcall(function()
  local K = modules.game_console
  if K.odinTab or type(K.addTabText) ~= "function" then return end
  K.odinTab = K.addTabText
  K.addTabText = function(t, ...) if type(t) == "string" and t:find(": odin %u ") then return end return K.odinTab(t, ...) end
end)
