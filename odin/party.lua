-- ABA PARTY: organiza em duas naves todos os chars da party, os seus e os de quem joga em outro computador (o motor esta em rede.lua)
Pala.usarAba("Tools") -- organizar.lua troca o nome desta aba para Party
local EU = player:getName()
local VOCN = { EK = "Knight", RP = "Paladin", ED = "Druid", MS = "Sorcerer" }
local MANDA = { EK = 1, RP = 2, MS = 3, ED = 4 } -- quem vai na frente: o EK; os mages por ultimo, atras de todos
local rascunho = nil -- nome -> 1, 2 ou 0 (fora), enquanto voce monta

Pala.titulo("Naves da party", true)
local info = Pala.texto("")
local soc = Pala.texto("", "#9df0ae")
Pala.switch("socorroNick", "Socorro pelo nick", "Cadastre um char de cada computador, e cada um cadastra um seu. Nao precisa de party: qualquer PvP em um, os outros largam a hunt e vao ajudar")
-- ligado nos PCs do dono; para os amigos a escolha e deles, porque quem pega a caveira e o char deles
if cfg.abrirJunto == nil then cfg.abrirJunto = cfg.padraoVer == nil or tostring(cfg.padraoVer):find("%-n$") ~= nil end
if cfg.ajudarSempre == nil then cfg.ajudarSempre = true end
Pala.switch("ajudarSempre", "Ajudar em qualquer PvP", "Um PC ligado esta em PvP: os outros largam a hunt e vao correndo, contra qualquer player. So nao vao contra quem ja matou o limite de mortes: esse fica 1 hora na lista. Desligado: depois do limite esperam 15 min antes de ajudar contra os outros")
if not cfg.listaV1 then cfg.listaV1 = true if (tonumber(cfg.limiteMortes) or 0) == 0 then cfg.limiteMortes = 3 end end -- 28/12: a lista de 1 hora ligada em todos os PCs. Depois disto o numero e seu
Pala.switch("abrirJunto", "Abrir PK junto", "Quem esta ligado abriu PK em alguem: os chars deste PC vao na hora e batem no alvo, mesmo sem caveira e mesmo com limite de mortes. CUIDADO: os seus chars pegam caveira. Desligado: vao, mas so batem em quem tem caveira")
macro(1500, function() local t = Pala.socorroTexto() if soc:getText() ~= t then soc:setText(t) end end)
local bAceitar = Pala.botao("ACEITAR O CONVITE DA NAVE", function() local p = Pala.redePedido if p then Pala.redeAceitar(p.nome) Pala.redeOuvir(p.nome, "N", p.m) end end)
bAceitar:setTooltip("Os seus chars passam a entrar na nave que ele montar. Voce sai quando quiser no botao SAIR")
local bSalvar, bDividir, bJuntar, bReforco, bSair

-- todos que podem entrar: meus chars ligados e quem esta na party com o ODIN
local function todos()
  local l, tem = {}, {}
  local function por(nome, voc, nivel, meu, situacao) if not tem[nome] then tem[nome] = true table.insert(l, { nome = nome, voc = voc, lvl = tonumber(nivel) or 0, meu = meu, sit = situacao }) end end
  por(EU, cfg.voc, lvl(), true)
  for _, s in ipairs(Pala.meusChars()) do por(s.nome, s.voc, s.lvl, true) end
  for nome, e in pairs(Pala.redeEstados) do if e.odin and not Pala.meuChar(nome) and (now - (e.ouviO or -1e9) < 180000 or now - e.ouvi < 60000) then por(nome, e.voc, e.lvl, false) end end
  local p = Pala.redePlano()
  for _, n in ipairs(p and p.naves or {}) do for _, x in ipairs(n) do local e = Pala.redeEstados[x] por(x, e and e.voc, e and e.lvl, Pala.meuChar(x), "fora do ar") end end
  for _, c in ipairs(getSpectators(false)) do if c:isPlayer() and not c:isLocalPlayer() and c:isPartyMember() then por(c:getName(), nil, 0, Pala.meuChar(c:getName()), "sem ODIN") end end
  table.sort(l, function(a, b)
    if a.meu ~= b.meu then return a.meu end
    local x, y = MANDA[a.voc] or 9, MANDA[b.voc] or 9
    if x ~= y then return x < y end
    if a.lvl ~= b.lvl then return a.lvl > b.lvl end
    return a.nome < b.nome
  end)
  return l
end
Pala.partyTodos = todos
local function atual() -- como esta agora: nome -> nave
  if rascunho then return rascunho end
  local r, p = {}, Pala.redePlano()
  if p then for n, l in ipairs(p.naves) do for _, x in ipairs(l) do r[x] = n end end end
  return r
end
-- de 3 em 3, sem separar quem joga no mesmo computador quando da
function Pala.partyDividir3(l)
  local r, q = {}, { 0, 0 }
  local meus, deles = {}, {}
  for _, s in ipairs(l) do if s.sit ~= "sem ODIN" then table.insert(s.meu and meus or deles, s) end end
  local function por(s, a) local n = q[a] < 3 and a or q[3 - a] < 3 and 3 - a or 0 r[s.nome] = n if n > 0 then q[n] = q[n] + 1 end end
  for _, s in ipairs(meus) do por(s, 1) end
  for _, s in ipairs(deles) do por(s, 2) end
  if #deles == 0 and #meus > 1 and #meus <= 3 or q[2] == 0 then -- so gente minha, ou coube tudo numa: metade para cada lado
    r, q = {}, { 0, 0 }
    for i, s in ipairs(#meus > 0 and meus or deles) do por(s, i % 2 == 1 and 1 or 2) end
  end
  return r
end
local function aplicar(r)
  local naves = { {}, {} }
  for _, s in ipairs(todos()) do local n = r[s.nome] if (n == 1 or n == 2) and s.sit ~= "sem ODIN" then table.insert(naves[n], s) end end
  local nomes = { {}, {} }
  for n = 1, 2 do
    table.sort(naves[n], function(a, b) -- a ordem da fila: EK, RP e depois os mages
      local x, y = MANDA[a.voc] or 9, MANDA[b.voc] or 9
      if x ~= y then return x < y end
      if a.meu ~= b.meu then return a.meu end
      if a.lvl ~= b.lvl then return a.lvl > b.lvl end
      return a.nome < b.nome
    end)
    for _, s in ipairs(naves[n]) do table.insert(nomes[n], s.nome) end
  end
  if #nomes[1] + #nomes[2] > 14 then return Pala.aviso("No maximo 14 chars nas duas naves.", "perigo") end
  rascunho = nil
  if not Pala.redeDefinir(nomes) then return end
  Pala.aviso(#nomes[2] > 0 and "DUAS NAVES: todos ao templo para organizar." or "UMA NAVE com todos: ao templo para juntar.", "ok")
end
Pala.partyAplicar = aplicar
local function possoMandar()
  local m = Pala.quemManda()
  if m then Pala.aviso("Quem organiza e " .. m .. ". Para voce organizar, clique em SAIR.", "perigo") return false end
  return true
end

bDividir = Pala.botao("DIVIDIR DE 3 EM 3", function() if possoMandar() then aplicar(Pala.partyDividir3(todos())) end end)
bDividir:setTooltip("Uma nave por hunt. Os seus chars ficam juntos e os do outro computador tambem. Depois clique nos nomes para mudar")
bJuntar = Pala.botao("JUNTAR NUMA NAVE SO", function() if possoMandar() then local r = {} for _, s in ipairs(todos()) do r[s.nome] = 1 end aplicar(r) end end)
bJuntar:setTooltip("Todos na mesma hunt, em fila, um atras do outro")
bReforco = Pala.botao("REFORCO DAS NAVES", function()
  local p = Pala.redePlano()
  if not p then return Pala.aviso("Monte as naves primeiro.") end
  Pala.redeEscrever("divisao", { rede = true, reforco = not p.reforco })
end)
bReforco:setTooltip("PK atacou uma nave: a outra larga a hunt e vai ajudar. Quem pode bater bate; os outros empurram, trapam, jogam MW e limpam o fogo")
local caixa = setupUI([[
Panel
  layout:
    type: verticalBox
    fit-children: true
]])
bSalvar = Pala.botao("SALVAR AS NAVES", function() if rascunho and possoMandar() then aplicar(rascunho) end end)
bSalvar:setTooltip("Todos passam no templo e saem ja organizados")
bSair = Pala.botao("DESLIGAR AS NAVES", function()
  rascunho = nil
  if Pala.quemManda() then Pala.redeSair() Pala.porQuemManda(nil) return Pala.aviso("SAIU: os seus chars nao obedecem mais.", "ok") end
  if not Pala.redePlano() then return Pala.aviso("As naves da party ja estao desligadas.") end
  Pala.redeDesligar()
  Pala.aviso("Naves da party DESLIGADAS.", "ok")
end)

local linhas, feitas = {}, nil
local function por(b, t, ver, cor)
  if t and b:getText() ~= t then b:setText(t) end
  if b.odinVer ~= ver then b.odinVer = ver b:setVisible(ver) end
  if cor and b.odinCor ~= cor then b.odinCor = cor b:setColor(cor) end
end
local function pintar()
  local l, r, manda, plano, pedido = todos(), atual(), Pala.quemManda(), Pala.redePlano(), Pala.redePedido
  if pedido and now - pedido.t > 150000 then Pala.redePedido, pedido = nil, nil end
  local nomes = {}
  for _, s in ipairs(l) do nomes[#nomes + 1] = s.nome end
  local chave = table.concat(nomes, ",")
  if chave ~= feitas then
    feitas = chave
    for _, w in pairs(linhas) do w:destroy() end
    linhas = {}
    for _, s in ipairs(l) do
      local w = setupUI([[
TyrLinha
  height: 38
  text-align: topLeft
  text-offset: 9 5
  UIWidget
    id: dono
    anchors.left: parent.left
    anchors.top: parent.top
    anchors.bottom: parent.bottom
    width: 3
    phantom: true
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
]], caixa)
      w:setTooltip("Clique: NAVE 1, NAVE 2 ou FORA. Azul = seu PC, laranja = outro PC. Depois clique em SALVAR")
      w.onClick = function()
        if not possoMandar() then return end
        if s.sit == "sem ODIN" then return Pala.aviso(s.nome .. " precisa do ODIN aberto e ligado.", "perigo") end
        local novo = {}
        for k, v in pairs(atual()) do novo[k] = v end
        local n = novo[s.nome] or 0
        novo[s.nome] = n == 0 and 1 or n == 1 and 2 or 0
        rascunho = novo
        Pala.pintarParty()
      end
      linhas[s.nome] = w
    end
  end
  local lider = {}
  for _, s in ipairs(l) do local n = r[s.nome] if n and n > 0 and s.sit ~= "sem ODIN" then local x = lider[n] if not x or (MANDA[s.voc] or 9) < (MANDA[x.voc] or 9) then lider[n] = s end end end
  if not rascunho and plano then for n = 1, 2 do lider[n] = plano.naves[n] and plano.naves[n][1] and { nome = plano.naves[n][1] } or nil end end
  local ag = 0
  for _, s in ipairs(l) do
    local w, n = linhas[s.nome], r[s.nome] or 0
    if not s.meu then ag = ag + 1 end
    if w:getText() ~= s.nome then w:setText(s.nome) end
    local t = s.sit == "sem ODIN" and "sem ODIN" or (VOCN[s.voc] or "?") .. "  " .. s.lvl .. (lider[n] and lider[n].nome == s.nome and "  lider" or "") .. (s.sit and "  (" .. s.sit .. ")" or "")
    if w.quem:getText() ~= t then w.quem:setText(t) end
    local q = n > 0 and "NAVE " .. n or "FORA"
    if w.qual:getText() ~= q then w.qual:setText(q) end
    w:setColor(s.sit and "#8f8f99" or "#ffffff")
    w.quem:setColor("#e9c46a")
    w.qual:setColor(n == 1 and "#8fc7ff" or n == 2 and "#ffb86a" or "#6d6d76")
    w.dono:setBackgroundColor(s.meu and "#7ab9ff" or "#ff9a3c")
  end
  local _, falta = Pala.naveDivisao()
  local t = pedido and pedido.nome .. "\nquer montar a nave com voce" or rascunho and "Mudou. Clique em SALVAR\npara organizar" or plano and falta and "Organizando: todos\nvao passar no templo"
    or plano and ((manda and "Quem manda: " .. manda or "Ligado: voce manda") .. "\n" .. (#(plano.naves[2] or {}) > 0 and "2 hunts ao mesmo tempo" or "uma nave so")) or ag == 0 and "Convide alguem abaixo.\nQuem entrar na party aparece" or "Clique nos nomes ou\nem DIVIDIR DE 3 EM 3"
  if info:getText() ~= t then info:setText(t) end
  por(bAceitar, pedido and "ACEITAR " .. pedido.nome:upper():sub(1, 14) or nil, pedido ~= nil, "#9df0ae")
  por(bSalvar, nil, rascunho ~= nil, "#9df0ae")
  por(bReforco, "REFORCO: " .. (plano and plano.reforco and "LIGADO" or "DESLIGADO"), plano ~= nil and #(plano.naves[2] or {}) > 0, plano and plano.reforco and "#9df0ae" or "#e9d7a6")
  por(bDividir, nil, manda == nil)
  por(bJuntar, nil, manda == nil)
  por(bSair, manda and "SAIR (NAO OBEDECER)" or "DESLIGAR AS NAVES", manda ~= nil or plano ~= nil)
end
Pala.pintarParty = pintar
pintar()
macro(1000, pintar)
local avisei = nil
macro(1000, function() local p = Pala.redePedido if p and p.nome ~= avisei then avisei = p.nome Pala.aviso(p.nome .. " quer montar a nave com voce: aba PARTY, ACEITAR.", "ok") end end)
