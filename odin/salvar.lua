-- SALVAR O COMPANHEIRO: no PvP, alguem da nave ficou sem mana (ou quase morrendo)? Todos os outros largam a posicao, COLAM nele e ficam potando.
-- A potion no outro vale igual, e quem recebe nao tem limite: toma a dele e a de cada um. De longe o servidor quase nunca aceita, por isso cola.
-- Quem precisa tambem anda ate o mais perto, e fica parado quando tem alguem do lado. Cada char decide sozinho, com os mesmos numeros: escolhem o mesmo.
-- So nao vai quem tambem esta mal. Bater continua: quem bate de longe segue batendo.
local EU = player:getName()
if cfg.salvarNave == nil then cfg.salvarNave = true end
-- abaixo disto precisa de ajuda; so termina quando passa do segundo numero
local MANA = { EK = { 15, 45 }, RP = { 35, 70 }, ED = { 45, 80 }, MS = { 45, 80 } } -- a mana do mago e a vida dele
local VIDA = { EK = { 40, 75 }, RP = { 40, 75 }, ED = { 45, 80 }, MS = { 45, 80 } }
local quem, desde, dito = nil, -1e9, nil
local function plano(a, b) return math.max(math.abs(a.x - b.x), math.abs(a.y - b.y)) end
local function mal(voc, hp, mp, folga) -- quanto falta; nil = esta bem. folga: ja estava sendo ajudado, so solta bem recuperado
  local m, v = MANA[voc], VIDA[voc]
  if not m or hp <= 0 then return end
  local k = folga and 2 or 1
  local n
  if mp <= m[k] then n = (100 - mp) * (voc == "EK" and 0.6 or 1.3) end
  if hp <= v[k] then n = math.max(n or 0, 100 - hp) end
  return n
end
local function lista() -- todos da nave na briga, eu junto: { nome, voc, hp, mp, pos }
  local l = {}
  local function por(s)
    if s and s.nome and s.pos and s.pos.z == posz() and not s.pz and (tonumber(s.hp) or 0) > 0 and MANA[s.voc] then l[#l + 1] = { nome = s.nome, voc = s.voc, hp = s.hp, mp = tonumber(s.mp) or 100, pos = s.pos } end
  end
  l[1] = { nome = EU, voc = cfg.voc, hp = hppercent(), mp = manapercent(), pos = pos() }
  local ja = {}
  for _, s in ipairs(Pala.naveEstados()) do if not ja[s.nome] and s.nome ~= EU then ja[s.nome] = true por(s) end end
  local L = Pala.naveMC() and Pala.naveLider()
  if L and L.nome ~= EU and not ja[L.nome] then por(L) end
  return l
end
local function procurar()
  if not cfg.salvarNave or Pala.questAtiva() or not Pala.naveOn() or isInPz() or hppercent() <= 0 or not (Pala.emPvp or Pala.revidando()) or Pala.voltando() or Pala.reforcoSai(EU) or Pala.recuoSo() then return end
  local l, melhor, nota = lista(), nil, nil
  for _, x in ipairs(l) do
    local meu = quem and quem.nome == x.nome
    local n = mal(x.voc, x.hp, x.mp, meu)
    if n and x.nome ~= EU and plano(x.pos, pos()) > 20 then n = nil end -- longe demais: chegaria tarde
    if n then
      if meu then n = n + 25 end -- nao fica trocando de um para o outro
      if not nota or n > nota or n == nota and x.nome < melhor.nome then melhor, nota = x, n end
    end
  end
  if melhor and #l < 2 then return end
  return melhor, l
end
local pertoDeMim
macro(100, function()
  local m, l = procurar()
  pertoDeMim = nil
  if not m then
    if quem and dito then Pala.arquivo("potar.txt", "SALVAR: fim com " .. quem.nome .. " em " .. math.floor((now - desde) / 1000) .. " s") end
    quem, dito = nil, nil
    return
  end
  if not quem or quem.nome ~= m.nome then desde, dito = now, nil end
  quem = m
  if m.nome == EU then -- o mais perto de mim que pode ajudar
    for _, x in ipairs(l) do if x.nome ~= EU and (not pertoDeMim or plano(x.pos, pos()) < plano(pertoDeMim.pos, pos())) then pertoDeMim = x end end
    if pertoDeMim and plano(pertoDeMim.pos, pos()) > 20 then pertoDeMim = nil end
  end
  if not dito and now - desde > 300 then
    dito = true
    Pala.arquivo("potar.txt", "SALVAR: " .. m.nome .. " hp " .. m.hp .. " mp " .. m.mp .. (m.nome == EU and " (sou eu)" or ", eu a " .. plano(m.pos, pos()) .. " sqm"))
    Pala.aviso(m.nome == EU and "SEM " .. (mal(m.voc, 100, m.mp) and "MANA" or "VIDA") .. ": a nave vem me potar." or "COLAR E POTAR " .. m.nome .. "!", "perigo")
  end
end)
-- quem a nave esta salvando agora: nome, se sou eu. Nil quando eu tambem estou mal demais para largar a minha posicao
function Pala.salvandoQuem()
  if not quem then return end
  if quem.nome ~= EU and (hppercent() <= cfg.hpCritico or mal(cfg.voc, hppercent(), manapercent()) and plano(quem.pos, pos()) > 6) then return end
  return quem.nome, quem.nome == EU
end
-- o passo e meu: revide.lua e nave.lua nao mexem enquanto isto for verdade
function Pala.salvarAnda()
  local n, eu = Pala.salvandoQuem()
  if not n or #Pala.teclasDeAndar() > 0 then return false end
  return not eu or pertoDeMim ~= nil
end
local function destino() -- onde ele esta de verdade: na tela vale a posicao do client, nao a do arquivo
  local x = quem.nome == EU and pertoDeMim or quem
  local c = x and getPlayerByName(x.nome)
  local p = c and c:getPosition()
  return p and p.z == posz() and p or x and x.pos
end
macro(50, function()
  if not Pala.salvarAnda() then return end
  local p = destino()
  if not p then return end
  if g_game.getChaseMode() == 1 then g_game.setChaseMode(0) end -- senao o ataque puxa de volta para o inimigo
  if g_game.isFollowing() then g_game.cancelFollow() end
  if CaveBot.isOn() then CaveBot.delay(400) end
  if plano(p, pos()) <= 1 then -- colado: fica
    if Pala.donoDoPasso() then Pala.pararPassos() end
    return
  end
  Pala.liso(p, { prec = 1, raio = 40, max = 8, dono = "salvar", tent = { { pisoLimpo = true, precision = 1 }, { precision = 1 }, { precision = 1, ignoreCreatures = true } } })
end)
-- sem potion de mana nao da para dar mana: avisa quem precisa comprar
local avisei = -1e9
macro(5000, function()
  if not cfg.salvarNave or not cfg.potarAliado or not Pala.naveOn() or #Pala.naveEstados() == 0 or not Pala.temBackpackAberta() or now < 60000 or now - avisei < 3600000 or Pala.temManaPraDar() then return end
  avisei = now
  Pala.aviso(EU .. " esta sem potion de mana na BP: compre algumas, e com ela que ele salva os outros no PvP.", "perigo")
  Pala.arquivo("piloto.txt", "salvar: sem potion de mana para dar aos outros")
end)
Pala.usarAba("Main")
Pala.switch("salvarNave", "Colar e potar no PvP", "Alguem da nave ficou sem mana ou quase morrendo no PvP: todos os outros colam nele e ficam potando ate ele se recuperar")
