-- REFORCO: PK atacou a nave, o seu char que caca sozinho larga a hunt e entra na briga.
-- Lutam no maximo 3 chars seus, e so 2 batem no mesmo player (o servidor barra o 3o). O 3o ajuda: trapa, chute, MW. O 4o so sai de perto.
-- Conversa pelo arquivo nave/reforco.json, escrito so por quem vem ajudar: { nome, alvo, fase = "vindo" ou "chegou", sai = {nomes}, hora }
-- COM DUAS NAVES, uma socorre a outra: o arquivo leva tambem de, para (numeros das naves) e vem (todos da nave que ajuda). Quando ela chega,
-- os dois grupos viram um time so (nave.lua) ate a briga acabar. Continua valendo o maximo de 3 na briga: o que sobra espera no templo
Pala.usarAba("Nave")
local EU = player:getName()
local MAX_NA_BRIGA = 3 -- escolha do dono: 3 chars seus no PvP (regra 13). O que sobra nao faz nada, so sai de perto. Amigos nao contam
local ARQ = "/bot/" .. modules.game_bot.contentsPanel.config:getCurrentOption().text .. "/nave/reforco.json"
local function meu3(n) return n == EU or not Pala.naveGrupo().rede or Pala.meuChar(n) end -- o limite de 3 e por computador: char de outro PC nao ocupa vaga
local function perto(a, b) return a and b and a.z == b.z and getDistanceBetween(a, b) or 999 end
local function anota(t) Pala.arquivo("reforco.txt", t) end

local R, lidoEm, chegouEm = nil, -1e9, nil
function Pala.reforcoAtual()
  if now - lidoEm >= 150 then
    lidoEm = now
    local ok, t = pcall(function() return g_resources.fileExists(ARQ) and json.decode(g_resources.readFileContents(ARQ)) end)
    local G = Pala.naveGrupo()
    R = ok and type(t) == "table" and t.nome and os.time() - (tonumber(t.hora) or 0) <= 6 and (t.quatro and G.on or (t.para and Pala.naveNumero() or G.on and not t.para) and Pala.naveReforco()) and t or nil
    if not R or R.fase ~= "chegou" then chegouEm = nil elseif not chegouEm then chegouEm = now end
  end
  return R
end
-- quem vinha com a nave que ajuda e nao cabe nos 3 nem chega a ir: fica no templo desde a saida
local function saindo(nome) return R ~= nil and (R.fase == "chegou" or R.para and table.contains(R.vem or {}, nome)) and table.contains(R.sai or {}, nome) end
function Pala.reforcoSai(nome) Pala.reforcoAtual() return saindo(nome) end
function Pala.souReforco() local r = Pala.reforcoAtual() return r ~= nil and r.nome == EU end
-- quem nao pode lutar agora: o que cedeu o lugar, e o reforco enquanto ele nao saiu de verdade
function Pala.foraDaBriga()
  local r = Pala.reforcoAtual()
  if not r then return Pala.sobroNaBriga() end
  local ajudo = r.nome == EU or r.para and table.contains(r.vem or {}, EU)
  if r.fase ~= "chegou" then return ajudo and (saindo(EU) or getPlayerByName(r.alvo) ~= nil) end -- vindo: me defendo no caminho, mas nele so bato depois de avisar
  if saindo(EU) then return true end
  if not ajudo then return false end
  if now - (chegouEm or now) < 600 then return true end -- da tempo de todos verem que cheguei
  for _, n in ipairs(r.sai or {}) do
    local s = Pala.naveVivo(n)
    if s and (s.hp or 0) > 0 and not s.ret and not s.pz and perto(pos(), s.pos) <= 15 then return true end
  end
  return false
end

-- ---------------------------------------------------------------- quem vem ajudar
local meu = nil -- { alvo, hunt, fase, sai, semBriga }
local brigaDesde, brigaNome, ultimoFim = nil, nil, -1e9
local function gravar(t) pcall(function() g_resources.writeFileContents(ARQ, json.encode(t)) end) lidoEm = -1e9 end
-- a nave que eu ajudaria: a outra, se ha duas; senao a unica que existe
local function atacada() return Pala.outraNave() or Pala.naveGrupo() end
local function daNave()
  local l = {}
  local function por(n) if n and not table.contains(l, n) then table.insert(l, n) end end
  local r = Pala.reforcoAtual()
  for _, g in ipairs(r and r.para and r.fase == "chegou" and { Pala.naveGrupo(), Pala.outraNave() or {} } or { atacada() }) do
    por(g.lider)
    for _, n in ipairs(g.membros or {}) do por(n) end
  end
  if r and r.para and r.fase == "chegou" then for _, n in ipairs(r.vem or {}) do por(n) end end -- eu e os meus: juntos, o meu grupo passa a ser o de quem ajudo
  return l
end
-- a nave esta brigando? devolve o PK, a hunt, a menor vida e quem esta lutando
local function briga(so)
  local G = atacada()
  local nome, hp, lutando = nil, 100, {}
  for _, n in ipairs(daNave()) do
    local s = Pala.naveVivo(n)
    local a = s and (s.pvp or s.foco) -- qualquer PvP ativo conta, nao so o revide
    if s and (s.hp or 0) > 0 and not s.pz and a and (not so or a == so) and (s.luta or s.pkV and s.pkV.idade < 10000) then
      nome, hp = nome or a, math.min(hp, s.hp)
      table.insert(lutando, s)
    end
  end
  if not nome then return end
  local hunt = Pala.naveHunt(G.lider)
  if not hunt or not cfg.rotas[hunt] then hunt = Pala.huntAqui(lutando[1].pos) end -- o CaveBot de la parou por causa da briga: vale o lugar
  return nome, hunt, hp, lutando
end
-- quem cede o lugar: nunca o lider; o sorcerer antes do druid. Se eu fui escolhido para bater, o outro escolhido fica
local ORDEM = { MS = 1, RP = 2, EK = 3, ED = 4 }
local function quemSai(alvo)
  local G, l = Pala.naveGrupo(), {}
  local vivos = 0
  for _, n in ipairs(daNave()) do
    local s = Pala.naveVivo(n)
    if s and meu3(n) and (s.hp or 0) > 0 and not s.pz and perto(pos(), s.pos) <= 30 then
      vivos = vivos + 1
      if n ~= G.lider then table.insert(l, { n = n, k = (table.contains(G.batem or {}, EU) and table.contains(G.batem, n) and 10 or 0) + (ORDEM[s.voc] or 5) }) end
    end
  end
  table.sort(l, function(a, b) if a.k ~= b.k then return a.k < b.k end return a.n < b.n end)
  local sai = {}
  for i = 1, math.min(#l, vivos + 1 - MAX_NA_BRIGA) do table.insert(sai, l[i].n) end
  return sai
end
-- duas naves: ficam no maximo 3. Sai o sorcerer antes do RP, do EK e do druid (o paralyze nao pode faltar). Lider e quem voce marcou em
-- "Quem bate no player" so saem se nao houver outro
local function quemSobra()
  local meuG, G, l = Pala.naveGrupo(), atacada(), {}
  local function por(n, lider)
    local s = n == EU and { voc = cfg.voc, hp = hppercent() } or Pala.naveVivo(n)
    if s and meu3(n) and (s.hp or 0) > 0 then table.insert(l, { n = n, k = (lider and 20 or 0) + (table.contains(G.batem or {}, n) and 10 or 0) + (ORDEM[s.voc] or 5) }) end
  end
  for _, g in ipairs(G.lider == meuG.lider and { G } or { G, meuG }) do por(g.lider, true) for _, n in ipairs(g.membros or {}) do por(n) end end
  table.sort(l, function(a, b) if a.k ~= b.k then return a.k < b.k end return a.n < b.n end)
  local sai = {}
  for i = 1, #l - MAX_NA_BRIGA do table.insert(sai, l[i].n) end
  return sai
end
-- ja sei que sou o que sobra, antes mesmo de o lider avisar: nem o primeiro golpe sai daqui
local sobro, sobroEm = false, -1e9
function Pala.sobroNaBriga()
  if now - sobroEm < 400 then return sobro end
  sobroEm, sobro = now, false
  local G = Pala.naveGrupo()
  if not Pala.naveOn() or Pala.outraNave() or G.lider == EU then return false end
  local n = isInPz() and 0 or 1
  for _, l in ipairs({ { G.lider }, G.membros or {} }) do
    for _, x in ipairs(l) do
      local s = x ~= EU and Pala.naveVivo(x)
      if s and meu3(x) and (s.hp or 0) > 0 and not s.pz then n = n + 1 end
    end
  end
  sobro = n > MAX_NA_BRIGA and table.contains(quemSobra(), EU)
  return sobro
end
function Pala.reforcoPista() -- onde a nave esta vendo o PK, ou onde ela esta
  if not meu then return Pala.socorroPista() end
  local melhor, idade
  for _, n in ipairs(daNave()) do
    local s = Pala.naveVivo(n)
    local v = s and s.pkV
    if v and v.nome == meu.alvo and v.idade < 6000 and (not idade or v.idade < idade) then melhor, idade = { x = v.x, y = v.y, z = v.z }, v.idade end
  end
  if melhor then return melhor end
  for _, n in ipairs(daNave()) do local s = Pala.naveVivo(n) if s and (s.hp or 0) > 0 and not s.pz and (s.foco or s.pvp) == meu.alvo and s.pos then return { x = s.pos.x, y = s.pos.y, z = s.pos.z } end end
end
local function fim(motivo)
  if not meu then return end
  anota("fim do reforco contra " .. meu.alvo .. ": " .. motivo)
  meu, ultimoFim = nil, now
  gravar({})
end
-- naves juntas: quem mantem o arquivo vivo e o primeiro dos que estao na briga; se ele cair, o proximo assume sozinho
local semBriga, paz = nil, nil
local minhaBriga = { t = -1e9 }
local function naMao() local t = g_game.getAttackingCreature() return t and t:isPlayer() and Pala.alvoVivo(t) and t:getName() or nil end
local function cuidarDaJuncao(r)
  local vivos = {}
  for _, n in ipairs(daNave()) do
    local s = n ~= EU and Pala.naveVivo(n)
    if not saindo(n) and meu3(n) and (n == EU and hppercent() > 0 or s and (s.hp or 0) > 0) then table.insert(vivos, n) end
  end
  table.sort(vivos)
  local vez
  for i, n in ipairs(vivos) do if n == EU then vez = i end end
  if not vez then return end
  local alvo = Pala.focoPk() or briga() or naMao()
  -- ninguem mais em luta ha 20 s: acabou, mesmo que alguem ainda tenha o nome guardado. Cada nave volta para a sua
  local lutando = isInFight()
  for _, n in ipairs(daNave()) do local s = n ~= EU and Pala.naveVivo(n) lutando = lutando or s and s.luta and (s.hp or 0) > 0 end
  if lutando then paz = nil else paz = paz or now if now - paz > 20000 then alvo = nil end end
  if alvo then semBriga = nil else semBriga = semBriga or now end
  if semBriga and now - semBriga > 10000 + vez * 2000 then
    semBriga = nil
    anota("fim da briga: cada nave volta para a sua hunt")
    return gravar({})
  end
  if os.time() - (tonumber(r.hora) or 0) >= vez then
    r.hora, r.alvo = os.time(), alvo or r.alvo
    gravar(r)
  end
end
macro(300, function()
  local G = Pala.naveGrupo()
  local junta = Pala.reforcoAtual()
  if junta and junta.para and junta.fase == "chegou" then
    if meu and not junta.quatro then meu.juntou = true end
    return cuidarDaJuncao(junta)
  end
  semBriga = nil
  do local x = Pala.pvpAtivo() if x then minhaBriga.nome, minhaBriga.t = x, now end end
  -- NAVE DE 4 OU MAIS: comecou a briga, ficam 3 e o que sobra sai na hora (o lider avisa a todos pelo mesmo arquivo)
  if G.on and G.lider == EU and not Pala.outraNave() and not meu and hppercent() > 0 and not isInPz() then
    local n = 1
    for _, x in ipairs(G.membros or {}) do local s = Pala.naveVivo(x) if s and meu3(x) and (s.hp or 0) > 0 and not s.pz then n = n + 1 end end
    local alvo = n > MAX_NA_BRIGA and (Pala.focoPk() or briga() or naMao())
    if alvo then
      local sai = quemSobra()
      anota("briga com " .. alvo .. " na nave de " .. n .. ": sai " .. table.concat(sai, ", "))
      return gravar({ nome = "nave", quatro = true, alvo = alvo, fase = "chegou", sai = sai, hora = os.time(), de = 1, para = 1, vem = {} })
    end
  end
  if meu and meu.juntou then -- acabou: volto a liderar a minha nave
    if Pala.naveMC() then return end
    meu, ultimoFim = nil, now
    if type(cfg.caca) == "table" and cfg.caca.reforco then return Pala.pararCaca("a briga acabou") end
    if Pala.cacando() then return end
    if cfg.afk then Pala.voltarTemplo("fim da briga: juntar a nave", "cave") end
    return
  end
  if meu then
    local c = cfg.caca
    if not (G.on and Pala.naveReforco()) then fim("desligado") return Pala.pararCaca("reforco desligado") end
    if type(c) ~= "table" or not c.reforco then return fim("a caca acabou") end
    if hppercent() <= 0 then return fim("morri") end
    if briga(meu.alvo) or Pala.focoPk() == meu.alvo then meu.semBriga = nil else meu.semBriga = meu.semBriga or now end
    if meu.semBriga and now - meu.semBriga > 12000 then
      fim("a briga da nave acabou")
      return Pala.pararCaca("a briga da nave acabou")
    end
    if meu.fase == "vindo" and not isInPz() then
      local a, chegou = getPlayerByName(meu.alvo), false
      chegou = a ~= nil and a:getPosition() ~= nil and perto(pos(), a:getPosition()) <= 9
      if not chegou then local _, _, _, l = briga(meu.alvo) for _, s in ipairs(l or {}) do if perto(pos(), s.pos) <= 8 then chegou = true end end end
      if chegou then
        meu.fase, meu.sai = "chegou", meu.para and quemSobra() or quemSai(meu.alvo)
        anota("cheguei. Sai da briga: " .. (#meu.sai > 0 and table.concat(meu.sai, ", ") or "ninguem"))
        Pala.aviso("REFORCO: cheguei para ajudar a nave!", "perigo")
      end
    end
    if now - (meu.gravou or -1e9) >= 1000 or meu.fase ~= meu.gravada then
      meu.gravou, meu.gravada = now, meu.fase
      gravar({ nome = EU, alvo = meu.alvo, fase = meu.fase, sai = meu.sai or {}, hora = os.time(), de = meu.de, para = meu.para, vem = meu.vem })
    end
    return
  end
  -- estou cacando sozinho e a nave esta brigando
  if Pala.socorroIndo() then brigaDesde = nil return end -- ajudando a nave de outro PC (socorro.lua)
  if type(cfg.caca) == "table" and cfg.caca.reforco then return Pala.pararCaca("recarreguei no meio do reforco") end
  local outra = Pala.outraNave()
  if not Pala.naveReforco() then brigaDesde = nil return end
  if outra then if not outra.on or not G.on or G.lider ~= EU then brigaDesde = nil return end -- duas naves: quem decide ir e o lider da minha
  elseif not G.on or Pala.naveOn() or G.lider == EU then brigaDesde = nil return end
  if outra and not junta and Pala.naveNumero() == 2 and not (G.rede and not Pala.meuChar(outra.lider)) and Pala.revidando() then -- as duas ja brigam com o mesmo PK no mesmo lugar: viram um time so agora, senao passaria de 2 batendo
    local nome, _, _, l = briga(Pala.focoPk())
    for _, s in ipairs(nome and l or {}) do
      if perto(pos(), s.pos) <= 12 then
        meu = { alvo = nome, fase = "chegou", juntou = true, de = 2, para = 1, vem = { EU } }
        for _, n in ipairs(G.membros or {}) do table.insert(meu.vem, n) end
        meu.sai = quemSobra()
        anota("as duas naves no mesmo lugar contra " .. nome .. ": juntando")
        return gravar({ nome = EU, alvo = nome, fase = "chegou", sai = meu.sai, hora = os.time(), de = 2, para = 1, vem = meu.vem })
      end
    end
  end
  if now - ultimoFim < 8000 or hppercent() < 35 or Pala.cacaAtiva() or Pala.revidando() or Pala.comprandoStamina() or not Pala.cacando() then brigaDesde = nil return end
  local r = Pala.reforcoAtual()
  if r and r.nome ~= EU then return end -- outro ja esta indo
  local nome, hunt, hp = briga()
  if not nome or Pala.ignorado(nome) or Pala.protegido(nome) then brigaDesde = nil return end
  if outra and nome == minhaBriga.nome and now - minhaBriga.t < 30000 then -- era a MINHA briga e a outra nave veio me ajudar: nao saio atras dela
    local L = Pala.naveVivo(outra.lider)
    if not L or not L.pos or perto(pos(), L.pos) <= 60 or L.pz then brigaDesde = nil return end
  end
  if nome ~= brigaNome then brigaNome, brigaDesde = nome, now end
  brigaDesde = brigaDesde or now
  if now - brigaDesde < 700 then return end -- SEMPRE ajuda, forte ou fraco
  if Pala.medindo() then Pala.medirParar("indo ajudar a nave") end
  if not hunt or not cfg.rotas[hunt] then brigaDesde = now + 20000 return anota("nao sei o caminho da hunt da nave: " .. tostring(hunt)) end
  if not Pala.cacarReforco(nome, hunt) then brigaDesde = now + 20000 return end
  brigaDesde = nil
  meu = { alvo = nome, hunt = hunt, fase = "vindo" }
  if outra then
    meu.de, meu.para, meu.vem = Pala.naveNumero(), 3 - Pala.naveNumero(), { EU }
    for _, n in ipairs(G.membros or {}) do table.insert(meu.vem, n) end
    meu.sai = quemSobra()
    Pala.aviso("SOCORRO: indo ajudar a outra nave contra " .. nome .. "!", "perigo")
  end
  anota("a nave brigando com " .. nome .. " em " .. hunt .. ", vida " .. hp .. "%: indo")
end)

-- ---------------------------------------------------------------- quem cedeu o lugar sai de perto e vai para o templo
local falou = -1e9
function Pala.sairDaBriga() -- chamado pelo ciclo da nave
  local t = g_game.getAttackingCreature()
  if t then g_game.cancelAttack() end -- nem em bicho: a area pegaria o player
  if g_game.isFollowing() then g_game.cancelFollow() end
  if Pala.noTemplo() then return end
  if not isInFight() or isInPz() then if now - falou > 2500 then falou = now say("!templo") end return end
  Pala.recuar()
end
-- lider: acabou a briga, busca quem tinha saido
local saiu, acabou = nil, nil
macro(1000, function()
  local G = Pala.naveGrupo()
  if not G.on or G.lider ~= EU then saiu = nil return end
  local r = Pala.reforcoAtual()
  if r and r.fase == "chegou" then
    saiu, acabou = {}, nil
    for _, n in ipairs(r.sai or {}) do if table.contains(G.membros or {}, n) then table.insert(saiu, n) end end
    if #saiu == 0 then saiu = nil end
    return
  end
  if not saiu then return end
  if Pala.revidando() or hppercent() <= 0 then acabou = nil return end
  acabou = acabou or now
  if now - acabou < 5000 then return end
  local falta
  for _, n in ipairs(saiu) do local s = Pala.naveVivo(n) if s and perto(pos(), s.pos) > 20 then falta = n end end
  saiu, acabou = nil, nil
  if falta and Pala.cacando() and not Pala.voltando() and not Pala.noTemplo() then Pala.voltarTemplo("fim da briga: buscar " .. falta, "cave") end
end)

-- ---------------------------------------------------------------- pagina: quem bate e o botao do reforco
Pala.titulo("Quem bate no player", true)
local info = Pala.texto("", "#a9a9b5")
local caixa = setupUI([[
Panel
  layout:
    type: verticalBox
    fit-children: true
]])
local VOCS = { EK = "Knight", RP = "Paladin", ED = "Druid", MS = "Sorcerer" }
local linhas, feitas = {}, nil
local function pintar()
  local G = Pala.naveGrupo()
  local batem = G.batem or {}
  for nome, w in pairs(linhas) do
    local sim, s = table.contains(batem, nome), w.dados
    w:setBackgroundColor(sim and "#1f6b32" or "#18181d")
    w:setColor(sim and "#ffffff" or s and "#c4c4ce" or "#6d6d76")
    local papel = sim and "BATE" or #batem > 0 and "AJUDA" or ""
    w.papel:setText(papel)
    w.papel:setColor(sim and "#b9f5c6" or "#8d8d99")
    if w:getText() ~= nome then w:setText(nome) end
    local on = s and (nome == EU or Pala.naveOnline(nome))
    local t = s and (VOCS[s.voc] or tostring(s.voc or "?")) .. "  level " .. tostring(s.lvl or "?") .. (on and "" or "  (fora)") or ""
    if w.quem:getText() ~= t then w.quem:setText(t) end
    w.quem:setColor(sim and "#b9f5c6" or "#e9c46a")
  end
  local t = #batem == 0 and "Automatico: o mais forte\ne o druid no paralyze" or #batem == 1 and "Falta 1. O outro lugar\nfica no automatico" or "Os outros empurram,\ntrapam e jogam MW"
  if info:getText() ~= t then info:setText(t) end
end
function Pala.escolherQuemBate(nome) -- 2 no maximo: o terceiro clique troca com o que foi marcado primeiro
  local G, l = Pala.naveGrupo(), {}
  local tinha = false
  for _, n in ipairs(G.batem or {}) do if n == nome then tinha = true else table.insert(l, n) end end
  if not tinha then table.insert(l, nome) if #l > 2 then table.remove(l, 1) end end
  Pala.naveMudar({ batem = l })
  pintar()
  if #l > 0 then Pala.aviso("Batem no player: " .. table.concat(l, " e ") .. ".", "ok") else Pala.aviso("Quem bate no player: automatico.") end
end
local function montar()
  local l = { { nome = EU, voc = cfg.voc, lvl = lvl() } }
  for _, s in ipairs(Pala.naveMeus()) do table.insert(l, s) end
  table.sort(l, function(a, b) return a.nome < b.nome end)
  local nomes = {}
  for _, s in ipairs(l) do table.insert(nomes, s.nome) end
  local chave = table.concat(nomes, ",")
  if chave ~= feitas then
    feitas = chave
    for _, w in pairs(linhas) do w:destroy() end
    linhas = {}
    for _, nome in ipairs(nomes) do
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
    id: papel
    anchors.right: parent.right
    anchors.top: parent.top
    margin-top: 5
    margin-right: 6
    width: 44
    height: 14
    font: verdana-11px-antialised
    text-align: right
    phantom: true
]], caixa)
      w:setTooltip("Verde: este char bate no player. Maximo 2 dos seus. O paralyze conta como bater, entao deixe o druid verde se quiser paralyze")
      w.onClick = function() Pala.escolherQuemBate(nome) end
      linhas[nome] = w
    end
  end
  for _, s in ipairs(l) do if linhas[s.nome] then linhas[s.nome].dados = s end end
  pintar()
end
local bReforco = Pala.botao("REFORCO: DESLIGADO", function()
  local novo = not Pala.naveReforco()
  if Pala.naveNumero() then Pala.naveReforco(novo) else Pala.naveMudar({ reforco = novo }) end
  Pala.aviso(novo and "REFORCO LIGADO: PK atacou uma nave, a outra (ou quem caca sozinho) vai ajudar." or "Reforco desligado.", novo and "ok" or nil)
end)
bReforco:setTooltip("PK atacou a nave: a outra nave, ou o seu char que caca sozinho, larga a hunt e entra na briga. Lutam no maximo 3 seus: 2 batem e 1 ajuda. O outro so sai de perto")
montar()
macro(1000, function()
  montar()
  local on = Pala.naveReforco()
  local t = on and "REFORCO: LIGADO" or "REFORCO: DESLIGADO"
  if bReforco:getText() ~= t then bReforco:setText(t) bReforco:setColor(on and "#9df0ae" or Pala.cor("#e9d7a6")) end
end)
