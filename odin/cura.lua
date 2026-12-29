-- CURA E SUPORTE
Pala.usarAba("Main")
Pala.titulo("Cura", true)
Pala.switch("cura", "Cura por magia")
Pala.slider("hpLeve", "Cura leve: HP <= %d%", 30, 99)
Pala.slider("hpForte", "Cura forte: HP <= %d%", 20, 95)
Pala.slider("hpCritico", "Critico: HP <= %d%", 10, 80)
Pala.switch("utura", "Utura na luta")

Pala.titulo("Potions", true)
Pala.switch("potion", "Potion automatica", "Com os quadrados vazios escolhe sozinho a melhor do seu level")
Pala.switch("infinito", "Itens infinitos", "Suas potions e municao sao infinitas: nao conta quantidade nem avisa que esta acabando")
Pala.itens("potHpItem", "potMpItem", "Vida", "Mana")
local usando = Pala.texto("")
Pala.slider("potHp", "Usar com HP <= %d%", 10, 99)
Pala.slider("potMp", "Usar com MP <= %d%", 10, 99)

Pala.titulo("Suporte")
Pala.switch("haste", "Haste")
Pala.switch("antiParalyze", "Anti-paralyze")
Pala.switch("utito", "Utito na luta", "Knight: aumenta o dano. Paladin: atencao, divide a recarga com a cura (2s sem curar por magia)")
Pala.slider("utitoHp", "Utito com HP >= %d%", 50, 100)
Pala.switch("utamo", "Utamo vita (magos)", "Mantem o escudo de mana ligado")
if cfg.sio == nil then cfg.sio, cfg.sioHp = true, 92 end
Pala.switch("sio", "Exura sio (druid)", "Cura o aliado mais machucado da party ou da nave. O lider da nave tem prioridade")
Pala.slider("sioHp", "Sio com HP <= %d%", 30, 99)
Pala.switch("curaGrupo", "Curar em grupo (druid)", "exura gran mas res quando 2 ou mais aliados estiverem machucados perto")
Pala.slider("curaGrupoHp", "Grupo com HP <= %d%", 20, 95)
Pala.switch("treino", "Treinar magic level", "Em PZ, gasta a mana que sobra com magia de cura")
Pala.slider("treinoMp", "Treinar com MP >= %d%", 50, 100)

if cfg.potarAliado == nil then cfg.potarAliado, cfg.potarHp, cfg.potarMp = true, 75, 50 end
Pala.switch("potarAliado", "Potar a nave", "Voce esta bem e alguem da nave esta com pouca vida ou mana: usa a sua potion nele. A sua sempre vem primeiro")
Pala.slider("potarHp", "Potar com HP <= %d%", 20, 95)
Pala.slider("potarMp", "Potar com MP <= %d%", 10, 90)

macro(1000, function()
  if cfg.treino and isInPz() and manapercent() >= cfg.treinoMp then Pala.cast(Pala.voc().treino) end
end)

local function melhorCura(hpp)
  return Pala.curas(hpp <= Pala.v("hpForte") or hpp <= cfg.hpCritico)
end
-- a melhor haste que o level permite
function Pala.haste(reserva)
  for _, words in ipairs(Pala.voc().haste) do
    if Pala.cast(words, reserva) then return true end
  end
end
-- aliados machucados na tela, do mais urgente ao menos
local function aliadosFeridos(limite)
  local l, eu = {}, pos()
  for _, c in ipairs(getSpectators(false)) do
    local hp = c:getHealthPercent()
    if c:isPlayer() and not c:isLocalPlayer() and hp > 0 and hp <= limite and Pala.aliado(c) and (c:isPartyMember() or Pala.daNave(c:getName()) or Pala.ehAmigo(c:getName())) then
      local p = c:getPosition()
      local dx, dy = math.abs(p.x - eu.x), math.abs(p.y - eu.y)
      local tile = g_map.getTile(p)
      if dx <= 7 and dy <= 5 and (not tile or tile:canShoot()) then
        table.insert(l, { nome = c:getName(), hp = hp, d = math.max(dx, dy), ordem = hp - (Pala.liderNave and Pala.liderNave() == c:getName() and 12 or 0) })
      end
    end
  end
  table.sort(l, function(a, b) return a.ordem < b.ordem end)
  return l
end
-- o servidor aceitou o sio? a mana tem que cair; recusado 4x seguidas, passa um tempo so com a cura em grupo
local sioFalhas, sioVolta = 0, 0
local function curarAliado(v, hpp)
  if Pala.reforcoSai(player:getName()) then return false end -- fora da briga: so cuido de mim
  if not v.sio or hpp <= Pala.v("hpForte") or hpp <= cfg.hpCritico or Pala.magoPrecisaDaVita(hpp) then return false end
  local perto = 0
  if v.grupo and (cfg.curaGrupo or Pala.naveOn()) then -- pedia "nao ter sio", e quem nao tem sio ja saiu na linha de cima: nunca curava 2 de uma vez
    for _, a in ipairs(aliadosFeridos(cfg.curaGrupoHp)) do if a.d <= 4 then perto = perto + 1 end end
    local pior = perto >= 2 and aliadosFeridos(40)[1] -- alguem morrendo: o sio nele vem antes
    if perto >= 2 and not (pior and cfg.sio and now >= sioVolta) and Pala.cast(v.grupo) then return true end
  end
  if cfg.sio and now >= sioVolta then
    local a = aliadosFeridos(cfg.sioHp)[1]
    if a then
      if a.hp <= 40 and Pala.cast(v.sioForte, 0, a.nome) then return true end
      local antes = mana()
      if Pala.cast(v.sio, 0, a.nome) then
        local quando = now
        schedule(350, function()
          if mana() <= antes - 40 then sioFalhas = 0 return end
          if mana() > antes + 60 or math.abs((Pala.pocaoEm or -1e9) - quando) < 400 then return end -- caiu uma potion no mesmo instante: a mana nao prova nada
          sioFalhas = sioFalhas + 1
          if sioFalhas >= 4 then
            sioFalhas, sioVolta = 0, now + 300000
            Pala.aviso("O servidor recusou o exura sio. Usando a cura em grupo por 5 min.")
          end
        end)
        return true
      end
    end
  end
  return perto >= 1 and Pala.cast(v.grupo)
end
local function partyFerida()
  for _, c in ipairs(getSpectators(false)) do
    if c:isPlayer() and not c:isLocalPlayer() and (c:isPartyMember() or Pala.daNave(c:getName())) and c:getHealthPercent() > 0 and c:getHealthPercent() <= cfg.curaGrupoHp
      and getDistanceBetween(pos(), c:getPosition()) <= 4 then return true end
  end
end

macro(50, function()
  local hpp = hppercent()
  if hpp <= 0 then return end

  -- paralisado e fora de perigo: haste primeiro; em perigo a cura vem antes
  if cfg.antiParalyze and isParalyzed() and hpp > cfg.hpCritico and Pala.haste() then return end

  if curarAliado(Pala.voc(), hpp) then return end -- eu estou bem: o aliado vem antes da minha cura leve
  if cfg.cura and hpp <= math.max(Pala.v("hpLeve"), Pala.v("hpForte"), cfg.hpCritico) then
    for _, words in ipairs(melhorCura(hpp)) do
      if Pala.cast(words) then return end
    end
  end
  if cfg.antiParalyze and isParalyzed() and Pala.haste() then return end
  local v = Pala.voc()
  if v.escudo and cfg.utamo and not isInPz() and not hasManaShield() and manapercent() >= 15 and not Pala.eRingEmVezDeUtamo() and Pala.cast(v.escudo) then return end
  if v.grupo and not Pala.magoPrecisaDaVita(hpp) and not Pala.reforcoSai(player:getName()) and (cfg.curaGrupo or Pala.naveOn()) and hpp > cfg.hpCritico and Pala.canCast(v.grupo, Pala.reserva()) and partyFerida() and Pala.cast(v.grupo) then return end
  if hpp <= Pala.v("hpForte") or isInPz() then return end

  local target = Pala.alvo()
  if cfg.utura and v.utura and target and hpp < 97 then
    if Pala.cast(lvl() >= 100 and "utura gran" or "utura", Pala.reserva()) then return end
  end
  if cfg.utito and v.buff and target and hpp >= cfg.utitoHp and not hasPartyBuff() then
    if Pala.cast(v.buff, Pala.reserva() * 2) then return end
  end
  if cfg.haste and not hasHaste() then Pala.haste(Pala.reserva()) end
end)

-- LIMPAR: a briga acabou, mas fogo, veneno, energia, sangramento e curse continuam tirando vida e seguram o PZ lock.
-- Tira um por vez. Magia que o servidor recusa por vocacao fica de fora por 30 min
if cfg.limpar == nil then cfg.limpar = true end
Pala.switch("limpar", "Tirar fogo e veneno", "Acabou a briga com player (ou esta voltando ao templo): usa exana flam, pox, vis, kor e mort no que estiver ativo. Perto da PZ espera parado, para nao pisar em mais fogo")
local CONDICOES = { { function() return isBurning() end, "exana flam" }, { function() return isPoisioned() end, "exana pox" }, { function() return isEnergized() end, "exana vis" },
  { function() return isBleeding() end, "exana kor" }, { function() return isCursed() end, "exana mort" } }
local naoTenho, tentou = {}, nil
local brigouEm, brigando = -1e9, -1e9
onTextMessage(function(_, t)
  if not tentou or now - tentou.t > 700 then return end
  t = t:lower()
  if t:find("vocation") or t:find("learn") or t:find("magic level to") then naoTenho[tentou.w] = now + 1800000 Pala.arquivo("piloto.txt", tentou.w .. " recusada: " .. t:sub(1, 80)) tentou = nil end
end)
macro(100, function()
  if not cfg.limpar or hppercent() <= 0 then return end
  if Pala.emPvp or Pala.revidando() then brigouEm = now end
  -- so espera se o player com quem estou brigando esta NA TELA: marcado, mas longe, conta como briga acabada
  local alvo = Pala.alvo()
  local foco = Pala.revidando() and getPlayerByName(Pala.focoPk())
  if alvo and alvo:isPlayer() or foco and foco:getPosition() and foco:getPosition().z == posz() then brigando = now end
  if now - brigando < 1500 then return end
  if isInPz() then return end
  if not (hasPzLock() or now - brigouEm < 120000 or Pala.voltando() or not Pala.alvo() and isInFight()) then return end
  if hppercent() <= cfg.hpCritico then return end -- a cura vem primeiro
  for _, c in ipairs(CONDICOES) do
    if c[1]() and (naoTenho[c[2]] or 0) < now and Pala.cast(c[2]) then tentou = { w = c[2], t = now } return end
  end
  -- nao anda: parado, o fogo do chao nao queima de novo. Cada quadrado novo com fogo queimaria outra vez
end)
-- com PZ lock a PZ recusa a entrada. Chegou perto dela: fica PARADO ate o bloqueio acabar, em vez de ficar rodando no fogo
function Pala.esperarLock(d)
  if isInPz() or not hasPzLock() or d > 6 then return false end
  if player:isWalking() and #Pala.teclasDeAndar() == 0 then g_game.stop() end
  return true
end

-- melhor pocao da vocacao para o level (depois do reset desce sozinho)
local semItem = {} -- potion que o servidor recusou ha pouco: pula para a proxima
-- level que cada potion pede. Abaixo dele o client diz "Using the last..." mas nao enche nada
local POT_LVL = { [48226] = 200, [48224] = 200, [48225] = 200, [33196] = 150, [33195] = 150, [33194] = 150, [7643] = 80, [7642] = 80, [238] = 80, [239] = 80, [236] = 50, [237] = 50 }
function Pala.podePot(id, nivel) return (nivel or lvl()) >= (POT_LVL[id] or 0) end
local function melhorPocao(lista)
  local melhor
  for _, p in ipairs(lista) do
    if lvl() >= p[2] and Pala.podePot(p[1]) and (semItem[p[1]] or 0) <= now then
      melhor = melhor or p[1]
      if itemAmount(p[1]) > 0 then return p[1] end
    end
  end
  return melhor -- backpack fechada: tenta a melhor mesmo assim
end
function Pala.potionAtual(lowHp)
  local minha = lowHp and cfg.potHpItem or cfg.potMpItem
  -- a que a pessoa arrastou vale sempre que o level deixa. Morreu e desceu do level dela: usa a de baixo ate voltar
  if minha >= 100 and Pala.podePot(minha) then return minha end
  return melhorPocao(lowHp and Pala.voc().hp or Pala.voc().mp)
end

local usei = nil
local recusas = { t = -1e9 }
onTalk(function(n, _, _, t) if n == player:getName() and t:find("^Aaaah") then recusas = { t = -1e9 } end end)
-- TESTE no servidor: um char pota o outro. So em PZ. o.ordem = { nomes }: cada um recebe na sua vez; os outros dao um de cada vez, depois
-- ele mesmo, e no fim todos juntos. Fica tudo em potteste.txt
local testePot = nil
local relogioT = modules.corelib.g_clock
local function anotaT(t) Pala.arquivo("potteste.txt", (relogioT.millis() % 1000000) .. " " .. t) end
function Pala.testarPot(o)
  if not isInPz() or type(o.ordem) ~= "table" then return anotaT("so em PZ") end
  testePot = { o = o, t = now, hp = hp(), mp = mana() }
  anotaT("INICIO hp " .. hp() .. "/" .. maxhp() .. " mana " .. mana() .. "/" .. maxmana())
end
onTextMessage(function(_, t) if testePot and #t < 160 and not t:find("^You see") then anotaT("  servidor: " .. t) end end)
onTalk(function(n, _, _, t) if testePot and #t < 40 then anotaT("  fala " .. n .. ": " .. t) end end)
macro(20, function()
  local T = testePot
  if not T then return end
  local h, m = hp(), mana()
  if h ~= T.hp or m ~= T.mp then anotaT(string.format("MUDOU hp %+d mana %+d (agora %d, %d)", h - T.hp, m - T.mp, h, m)) T.hp, T.mp = h, m end
  local fase = 26000
  local i = math.floor((now - T.t) / fase) + 1
  local quem = T.o.ordem[i]
  if not quem or not isInPz() then testePot = nil return anotaT("FIM") end
  local dt = (now - T.t) % fase
  if T.i ~= i then T.i, T.feito = i, {} anotaT("== recebe " .. quem) end
  local function umaVez(k, em, f) if dt >= em and dt < em + 900 and not T.feito[k] then T.feito[k] = true f() end end
  local eu = player:getName()
  if quem == eu then
    for k = 0, 7 do umaVez("gasta" .. k, 500 + k * 1050, function() for _, w in ipairs(T.o.gasta and T.o.gasta[eu] or {}) do if Pala.cast(w) then anotaT("gastei: " .. w) return end end end) end
    umaVez("eu1", 19000, function() anotaT("EU TOMO " .. Pala.potionAtual(false)) Pala.usarItem(Pala.potionAtual(false)) end)
    umaVez("eu2", 21000, function() anotaT("EU TOMO " .. Pala.potionAtual(true)) Pala.usarItem(Pala.potionAtual(true)) end)
    umaVez("eu3", 23000, function() anotaT("EU TOMO JUNTO " .. Pala.potionAtual(false)) Pala.usarItem(Pala.potionAtual(false)) end)
    return
  end
  local c = getPlayerByName(quem)
  if not c then return end
  local d = getDistanceBetween(pos(), c:getPosition())
  local n = 0
  for _, x in ipairs(T.o.ordem) do if x ~= quem then n = n + 1 if x == eu then break end end end
  local base = 10000 + (n - 1) * 4500
  local function dar(id, r) anotaT("DOU " .. id .. " a " .. d .. " sqm" .. (r or "")) Pala.usarItem(id, c) end
  umaVez("a", base, function() dar(Pala.potionAtual(false)) end)
  umaVez("b", base + 1500, function() dar(Pala.potionAtual(true)) end)
  umaVez("c", base + 2500, function() dar(Pala.potionAtual(false), " (1 s depois da outra)") end)
  umaVez("j", 23000, function() dar(Pala.potionAtual(false), " JUNTO") end)
  umaVez("k", 24000, function() anotaT("EU TOMO A MINHA 1 s depois de dar") Pala.usarItem(Pala.potionAtual(false)) end)
end)

macro(200, function()
  if testePot then return end
  if not cfg.potion or hppercent() <= 0 then return end
  if now < (Pala.vezDoAliado or 0) and hppercent() > cfg.hpCritico + 15 and (manapercent() > 30 or cfg.voc == "EK") then return end -- alguem da nave esta morrendo e eu nao
  local lowHp, lowMp = hppercent() <= Pala.v("potHp"), manapercent() <= cfg.potMp
  -- mago vive da mana: a pocao de vida so ganha quando a mana esta boa ou a vida esta critica
  if lowHp and lowMp and Pala.voc().mago and hppercent() > cfg.hpCritico then lowHp = false end
  -- briga com player e escudo de mana ligado: o golpe sai da mana. A potion de mana segura 730 de dano, a de vida do mago cura so uns 150
  if lowHp and Pala.voc().mago and (Pala.emPvp or Pala.revidando()) and (hasManaShield() or Pala.eRingNoDedo()) and manapercent() < 97 then lowHp, lowMp = false, true end
  if now < (Pala.semPocao or 0) and hppercent() > cfg.hpCritico then return end -- a potion no mesmo instante cancela a runa da parede
  local id = (lowHp or lowMp) and Pala.potionAtual(lowHp)
  if id and lowMp and not lowHp and (semItem[id] or 0) > now then return end
  if id then usei = { id = id, t = now } Pala.usarItem(id) end
end)
-- nao tem essa potion na bag: para de pedir por 1 min (o pedido recusado ainda atrasa as outras)
onTextMessage(function(_, t)
  if not (usei and now - usei.t < 400 and t:find("^Sorry, not possible") and itemAmount(usei.id) == 0) then return end
  -- a recusa pode ser de OUTRA coisa (runa, passo) e a potion estar so numa BP fechada: uma recusa nao prova nada, e ficar 60 s sem tomar mata.
  -- So desiste depois de 4 recusas seguidas da mesma potion, sem nenhum gole no meio
  if recusas.id ~= usei.id or now - recusas.t > 8000 then recusas = { id = usei.id, n = 0 } end
  recusas.n, recusas.t = recusas.n + 1, now
  if recusas.n >= 4 then semItem[usei.id], recusas = now + (Pala.bpsTudoAberto() and 60000 or 10000), { t = -1e9 } end
end)

-- UM POTA O OUTRO. Medido no Primot em 24/12: a potion no outro vale igual (prime spirit +500 de mana, prime mana +730), quem recebe nao tem
-- limite (toma a dele e a dos outros ao mesmo tempo) e quem da gasta a propria vez, 1 por segundo. Por isso so da quem esta bem
local DA_HP = { 48226, 33196, 7643, 48224, 33195, 7642, 239 } -- da melhor para a pior; a health potion comum nao compensa
local DA_MP = { 48225, 33194, 48224, 33195, 238, 7642, 237 }
local function tenho(lista, nivel) for _, id in ipairs(lista) do if itemAmount(id) > 0 and Pala.podePot(id, nivel) then return id end end end -- vale o level de quem BEBE
if type(cfg.potarDist) ~= "number" then cfg.potarDist = 7 end
function Pala.temManaPraDar() for _, id in ipairs(DA_MP) do if itemAmount(id) > 0 then return true end end return false end
local dei, longeFalhou = nil, 0
-- o servidor disse o level que a potion pede: guarda e nao tenta de novo abaixo dele
onTalk(function(_, _, _, t)
  local n = tonumber(t:match("of level (%d+) or above may drink"))
  if n and usei and now - usei.t < 600 and n > lvl() and n <= 1000 then POT_LVL[usei.id] = math.max(POT_LVL[usei.id] or 0, n) end
end)
-- so sobrou potion acima do level (desceu morrendo): a cura fica sem mana e ninguem percebe. Avisa qual comprar, 1 vez a cada 10 min
local ruimDesde, avisoPot = nil, -1e9
macro(2000, function()
  if not cfg.potion or manapercent() > 40 or not Pala.temBackpackAberta() then ruimDesde = nil return end
  local id = Pala.potionAtual(false)
  if itemAmount(id) > 0 or not (itemAmount(48224) > 0 or itemAmount(48225) > 0) or lvl() >= 200 then ruimDesde = nil return end
  ruimDesde = ruimDesde or now
  if now - ruimDesde < 20000 or now - avisoPot < 600000 then return end
  avisoPot = now
  Pala.aviso("Sua potion prime so funciona no level 200. Compre " .. (Pala.nomesPot and Pala.nomesPot[id] or "uma menor") .. " para este level.", "perigo")
  Pala.arquivo("piloto.txt", "potion: a prime nao funciona no level " .. lvl() .. ", falta a " .. tostring(id))
end)
onTalk(function(nome, _, _, t) if dei and nome == dei.nome and t:find("^Aaaah") then dei.ok = true end end)
local vi = -1e9
function Pala.potarAlvo() -- quem mais precisa: nome, creature, id
  local id1, id2 = tenho(DA_HP, 9999), tenho(DA_MP, 9999)
  if not id1 and not id2 then return end
  local eu, melhor = pos(), nil
  local salvo, sou = Pala.salvandoQuem()
  if sou then salvo = nil end
  for _, c in ipairs(getSpectators(false)) do
    local h = c:getHealthPercent()
    if c:isPlayer() and not c:isLocalPlayer() and h > 0 then
      local nome = c:getName()
      local p = c:getPosition()
      if p and (Pala.daNave(nome) or c:isPartyMember() and Pala.redeTem(nome)) and p.z == eu.z then
        local dx, dy = math.abs(p.x - eu.x), math.abs(p.y - eu.y)
        local tile = g_map.getTile(p)
        if dx <= math.min(7, cfg.potarDist) and dy <= math.min(5, cfg.potarDist) and (not tile or tile:canShoot()) then
          local s = Pala.naveVivo(nome)
          local m = s and tonumber(s.mp) or 100
          local mago = s and (s.voc == "ED" or s.voc == "MS")
          local limiteMp = s and s.voc == "EK" and math.max(cfg.potarMp, 65) or cfg.potarMp -- o EK quase nunca carrega potion de mana
          local id, falta
          local id1, id2 = id1, id2
          if s and tonumber(s.lvl) then id1, id2 = tenho(DA_HP, s.lvl), tenho(DA_MP, s.lvl) end
          local este = salvo == nome -- a nave inteira esta em cima deste: enche ate o fim, a mana primeiro
          if este then limiteMp = math.max(limiteMp, 92) end
          if h <= (este and math.max(cfg.potarHp, 88) or cfg.potarHp) and id1 then id, falta = id1, 100 - h end
          if m <= limiteMp and id2 then local f = (100 - m) * (mago and 1.1 or 0.5) if not falta or f > falta then id, falta = id2, f end end -- a mana do mago tambem e a vida dele (utamo)
          if id and este then falta = falta + 1000 end
          if id and (not melhor or falta > melhor.falta) then melhor = { nome = nome, c = c, id = id, falta = falta, hp = h, mp = m, d = math.max(dx, dy), este = este } end
        end
      end
    end
  end
  return melhor
end
macro(100, function()
  if testePot or not cfg.potarAliado or not cfg.potion or hppercent() <= 0 or isInPz() then return end
  if now - (Pala.pocaoEm or -1e9) < 1050 and now - vi < 300 then return end
  vi = now
  if Pala.reforcoSai(player:getName()) then return end
  local a = Pala.potarAlvo()
  if not a then return end
  local urgente = (a.hp <= 40 or a.este) and hppercent() > cfg.hpCritico + 15 and (manapercent() > 30 or cfg.voc == "EK") -- ele esta morrendo e eu nao: ele vem antes da minha mana
  if urgente then Pala.vezDoAliado = now + 600 end
  if now - (Pala.pocaoEm or -1e9) < 1050 then return end
  if not urgente then
    if hppercent() <= math.min(Pala.v("potHp"), 85) or manapercent() <= cfg.potMp then return end
    if now < (Pala.semPocao or 0) then return end -- a potion no mesmo instante cancela a runa
  end
  local d = { nome = a.nome, d = a.d, t = now, hp = a.hp, mp = a.mp, id = a.id }
  dei = d
  Pala.usarItem(a.id, a.c)
  schedule(700, function()
    if d.d > 1 then -- se de longe o servidor nao aceitar, so de perto (senao ele poderia andar ate o alvo)
      longeFalhou = d.ok and 0 or longeFalhou + 1
      if longeFalhou >= 5 then longeFalhou, cfg.potarDist = 0, 1 Pala.arquivo("potar.txt", "de longe nao pega: so colado") end
    end
    local c = getPlayerByName(d.nome)
    local s = Pala.naveVivo(d.nome)
    Pala.arquivo("potar.txt", d.nome .. " com " .. d.id .. " a " .. d.d .. " sqm " .. (d.ok and "OK" or "nao") .. " hp " .. d.hp .. ">" .. (c and c:getHealthPercent() or "?") .. " mp " .. d.mp .. ">" .. tostring(s and s.mp))
  end)
end)

-- mostra qual potion esta valendo
local NOMES = {
  [48224] = "Prime Spirit", [33195] = "Ultimate Spirit", [7642] = "Great Spirit",
  [236] = "Strong Health", [266] = "Health Potion", [237] = "Strong Mana", [268] = "Mana Potion",
  [238] = "Great Mana", [33194] = "Ultimate Mana", [48225] = "Prime Mana",
  [239] = "Great Health", [7643] = "Ultimate Health", [33196] = "Supreme Health", [48226] = "Prime Health",
}
Pala.nomesPot = NOMES
function Pala.quantidade(id)
  local n = itemAmount(id)
  return cfg.infinito and n > 0 and "infinita" or n
end
local function descricao(id) return (NOMES[id] or ("item " .. id)) .. " (" .. Pala.quantidade(id) .. ")" end
macro(1000, function()
  usando:setText("HP: " .. descricao(Pala.potionAtual(true)) .. "\nMP: " .. descricao(Pala.potionAtual(false)))
end)
