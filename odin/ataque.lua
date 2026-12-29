-- ATAQUE: a melhor magia de cada grupo, a cada rodada, para a vocacao atual
Pala.usarAba("Main")
Pala.titulo("Ataque", true)
Pala.switch("magias", "Magias de ataque", "Usa no alvo atual (seu ou do TargetBot)")
Pala.switch("area", "Magias de area")
Pala.slider("minMobs", "Area com %d+ monstros", 1, 10)
Pala.switch("runa", "SD e Mega SD", "Usa quando bate mais que a melhor magia do seu level. Runas em bp aberta")
Pala.switch("runaArea", "Runas de area", "Avalanche, GFB, Thunderstorm e Stone Shower, quando batem mais que a magia. Runas em bp aberta")
Pala.slider("manaMin", "Atacar com MP >= %d%", 0, 90)
Pala.switch("aprender", "Aprender dano", "Mede o dano real de cada magia em cada monstro e passa a usar a que bate mais")
Pala.switch("alvoAuto", "Alvo inteligente", "Marca o monstro mais perto e com menos vida. Com o TargetBot ligado, quem escolhe e ele")
Pala.titulo("Seguranca", true)
Pala.switch("antiRed", "Anti-red", "Com player de fora da party na tela, usa so magia de alvo unico")
Pala.switch("atacarPlayer", "Magias em player", "So age no player que voce marcar")

-- monstro com mais vizinhos: a runa de area acerta mais gente mirando nele
function Pala.melhorCentro(target)
  local mobs = {}
  for _, c in ipairs(getSpectators(false)) do
    if c:isMonster() and c:getHealthPercent() > 0 and getDistanceBetween(pos(), c:getPosition()) <= 7 then table.insert(mobs, c) end
  end
  local melhor, mais = target, 0
  for _, c in ipairs(mobs) do
    local n = 0
    for _, o in ipairs(mobs) do
      if getDistanceBetween(c:getPosition(), o:getPosition()) <= 3 then n = n + 1 end
    end
    local tile = g_map.getTile(c:getPosition())
    if (n > mais or n == mais and c == target) and tile and tile:canShoot() then melhor, mais = c, n end
  end
  return melhor, mais
end

-- ---------------------------------------------------------------- dano real de cada magia
-- O servidor responde "A hydra loses 718 hitpoints due to your attack." e repete o nome da magia.
-- Somando o dano que chega junto com a magia, sabemos quanto ela bate naquele monstro.
if type(cfg.dano) ~= "table" then cfg.dano = {} end
for _, voc in pairs(cfg.dano) do -- zeros antigos em player eram golpe recusado: apaga, senao a magia forte nunca mais e escolhida
  if type(voc) == "table" and type(voc["@player"]) == "table" then for w, r in pairs(voc["@player"]) do if (r.d or 0) <= 0 then voc["@player"][w] = nil end end end
end
local golpes, pendentes = {}, {}
onTextMessage(function(_, text)
  local nome, v = text:lower():match("^(.-) loses (%d+) hitpoints? due to your attack")
  if not nome then return end
  nome = nome:gsub("^an? ", ""):gsub("^the ", "") -- alguns monstros (hydra) vem sem o artigo
  table.insert(golpes, { t = now, nome = nome, v = tonumber(v) })
  while golpes[1] and now - golpes[1].t > 2000 do table.remove(golpes, 1) end
end)

local function ficha(monstro, criar)
  local voc = cfg.dano[cfg.voc]
  if not voc then
    if not criar then return end
    voc = {}
    cfg.dano[cfg.voc] = voc
  end
  if not voc[monstro] and criar then
    local n = 0
    for _ in pairs(voc) do n = n + 1 end
    if n >= 40 then voc = {} cfg.dano[cfg.voc] = voc end -- nao deixa o arquivo crescer sem fim
    voc[monstro] = {}
  end
  return voc[monstro]
end

local ecos = {} -- quando cada golpe meu saiu
local function saiu(w, t) table.insert(ecos, { w = w, t = t }) if #ecos > 12 then table.remove(ecos, 1) end end
local function anotarDano(p)
  for _, e in ipairs(ecos) do if e.w ~= p.words and math.abs(e.t - p.eco) <= 120 then return end end -- outro golpe no mesmo instante: o dano viria somado
  local total = 0
  for _, g in ipairs(golpes) do
    if g.nome == (p.quem or p.monstro) and math.abs(g.t - p.eco) <= 90 then total = total + g.v end
  end
  if p.quem and total == 0 then return end -- player: zero quer dizer golpe recusado ou errado, nao magia fraca
  local f = ficha(p.monstro, true)
  local r = f[p.words] or { d = 0, n = 0 }
  local porAlvo = total / p.alvos
  r.n = r.n + 1
  r.d = r.d + (porAlvo - r.d) * math.max(0.15, 1 / r.n) -- media que acompanha o seu level
  f[p.words] = r
end
onTalk(function(name, _, _, text)
  if name ~= player:getName() then return end
  local dela = SPELLS[text:lower()]
  if dela and dela.p then saiu(text:lower(), now) end
  local p = pendentes[text:lower()]
  if not p or now - p.t > 1500 then return end
  pendentes[p.words] = nil
  p.eco = now
  schedule(110, function() anotarDano(p) end)
end)
-- runa nao tem palavra magica: vale o primeiro dano que chegar depois do uso
local function medirRuna(p)
  schedule(650, function()
    for _, g in ipairs(golpes) do
      if g.nome == (p.quem or p.monstro) and g.t > p.t and g.t - p.t <= 600 then
        p.eco = g.t
        saiu(p.words, g.t)
        return anotarDano(p)
      end
    end
  end)
end

local function amostras(monstro, words)
  local f = ficha(monstro)
  return f and f[words] and f[words].n or 0
end
-- imune pelo que foi medido, para bicho que nao esta na tabela: 8 golpes ou mais de magia no alvo e quase nada de dano,
-- sem nenhuma outra magia do mesmo elemento que funcione nele
local function aprendiImune(monstro, el)
  if Pala.conhece(monstro, el) then return false end
  local melhor, dele, prova = 0, 0, false
  for words, r in pairs(ficha(monstro) or {}) do
    if r.n >= 8 then
      melhor = math.max(melhor, r.d)
      local s = SPELLS[words]
      if s and Pala.elemento(words) == el then
        dele = math.max(dele, r.d)
        if not s.forma then prova = true end
      end
    end
  end
  return prova and melhor >= 100 and dele < melhor * 0.05
end
-- quanto vale 1 ponto da forca estimada neste monstro, pelo que ja foi medido
local function escala(monstro)
  local f, soma, n = ficha(monstro), 0, 0
  for words, r in pairs(f or {}) do
    if r.n >= 3 and SPELLS[words] then soma, n = soma + r.d / SPELLS[words].p, n + 1 end
  end
  return n > 0 and soma / n or 100
end
local function valor(monstro, words, alvos, un)
  local r = cfg.aprender and ficha(monstro)
  r = r and r[words]
  if r and r.n >= 3 and (r.d >= 10 or r.n >= 8) then return r.d * alvos end -- poucos zeros: foi golpe recusado, nao magia fraca
  return SPELLS[words].p * un * alvos * Pala.fraqueza(monstro, Pala.elemento(words)) * (cfg.aprender and 1.25 or 1) -- ainda nao medida: tem preferencia para ser testada
end

-- ---------------------------------------------------------------- quantos monstros a magia acerta
local LADOS = {
  [0] = function(dx, dy) return -dy, dx end, function(dx, dy) return dx, dy end,
  function(dx, dy) return dy, dx end, function(dx, dy) return -dx, dy end,
}
local function dentro(forma, dir, x, y)
  if forma.t == "circulo" then return x * x + y * y <= (forma.r + 0.5) * (forma.r + 0.5) end
  local f, w = LADOS[dir](x, y)
  w = math.abs(w)
  return forma.t == "frente" and f == 1 and w <= 1 or forma.t == "raio" and f >= 1 and f <= forma.n and w == 0
    or forma.t == "onda" and forma.l[f] ~= nil and w <= (forma.l[f] - 1) / 2
end
-- vale(aliadosDentro) diz se pode soltar com aliados dentro; teste = prefere acertar um, para saber se machuca
local function acertos(forma, mobs, aliados, vale, teste)
  if aliados and #aliados > 0 then
    local melhor, lado, comAliado, atual = 0, nil, 0, player:getDirection()
    for dir = 0, forma.t == "circulo" and 0 or 3 do
      local n, a = 0, 0
      for _, m in ipairs(mobs) do if dentro(forma, dir, m.x, m.y) then n = n + 1 end end
      for _, m in ipairs(aliados) do if dentro(forma, dir, m.x, m.y) then a = a + 1 end end
      if n > 0 and (a == 0 or vale) then
        local troca = n > melhor or n == melhor and dir == atual
        if teste and (a > 0) ~= (comAliado > 0) then troca = a > 0 end
        if melhor == 0 or troca then melhor, lado, comAliado = n, forma.t ~= "circulo" and dir or nil, a end
      end
    end
    return melhor, lado, comAliado
  end
  if forma.t == "circulo" then
    local n, r2 = 0, (forma.r + 0.5) * (forma.r + 0.5)
    for _, m in ipairs(mobs) do if m.x * m.x + m.y * m.y <= r2 then n = n + 1 end end
    return n
  end
  local melhor, lado, atual = 0, nil, player:getDirection()
  for dir = 0, 3 do
    local n = 0
    for _, m in ipairs(mobs) do
      local f, w = LADOS[dir](m.x, m.y)
      w = math.abs(w)
      if forma.t == "frente" and f == 1 and w <= 1
        or forma.t == "raio" and f >= 1 and f <= forma.n and w == 0
        or forma.t == "onda" and forma.l[f] and w <= (forma.l[f] - 1) / 2 then n = n + 1 end
    end
    if n > melhor or n == melhor and n > 0 and dir == atual then melhor, lado = n, dir end
  end
  return melhor, lado
end
Pala.acertos = acertos

-- ---------------------------------------------------------------- rotacao
-- A cada 2s: as magias que nao travam o grupo, depois a melhor de ataque, e a melhor especial em paralelo.
local proximo = 0
local quemApanha -- nome do player da vez
local function usar(e, monstro, reserva)
  if e.lado and player:getDirection() ~= e.lado then g_game.turn(e.lado) end
  if not Pala.cast(e.words, reserva) then return false end
  if (e.comAliado or 0) > 0 then Pala.areaPassou() end
  -- espaca um pouco enquanto mede, para o dano de uma nao se misturar com o da outra
  local medindo = cfg.aprender and monstro and e.alvos > 0
  if medindo then pendentes[e.words] = { words = e.words, monstro = monstro, quem = quemApanha, alvos = quemApanha and 1 or e.alvos, t = now } end
  proximo = now + (medindo and amostras(monstro, e.words) < 12 and 250 or 40)
  return true
end

macro(50, function()
  if not cfg.magias or now < proximo or isInPz() or Pala.combando() or now < (Pala.mudo or 0) or Pala.reforcoSai(player:getName()) or Pala.recuoSo() then return end -- quem sobra no PvP nao solta nada
  local target = Pala.alvo()
  if not target or target:isNpc() then return end
  local ehPlayer = target:isPlayer()
  -- finalizador: player quase morto recebe tudo, sem guardar mana
  local final = cfg.pvpFinal and ehPlayer and target:getHealthPercent() <= cfg.pvpFinalHp
  local revide = ehPlayer and Pala.revidando() and Pala.focoPk() == target:getName() -- PK com caveira que bateu primeiro
  if revide and not Pala.comCaveira(target) and not Pala.podeSemCaveira(target:getName()) then return end
  if ehPlayer and Pala.cercoQuer(target) then return end -- qualquer magia agora deixaria a parede sem sair
  if manapercent() < cfg.manaMin and not final and not revide then return end
  if ehPlayer and not cfg.atacarPlayer and not revide then return end
  local v = Pala.voc()
  if hppercent() <= cfg.hpCritico then -- a cura vem primeiro
    for _, words in ipairs(Pala.curas(true)) do if Pala.canCast(words) then return end end
  end

  local eu, onde = pos(), target:getPosition()
  local dist = getDistanceBetween(eu, onde)
  local _, stranger = Pala.arredores(3)
  local mobs, aliados = {}, {}
  local todosParty, menorLvl, menorHp, aguentam = true, 9999, 100, true
  for _, c in ipairs(getSpectators(false)) do
    if c:isPlayer() and not c:isLocalPlayer() and c ~= target and Pala.aliado(c) then
      local p = c:getPosition()
      table.insert(aliados, { x = p.x - eu.x, y = p.y - eu.y })
      if not c:isPartyMember() then
        todosParty = false
        local g = ehPlayer and 1 or 2 -- em bicho da para folgar mais: um golpe nele fora da party prende todo mundo fora da PZ
        for x = -g, g do -- fora da party daria caveira: folga, porque ele tambem anda
          for y = -g, g do if x ~= 0 or y ~= 0 then table.insert(aliados, { x = p.x - eu.x + x, y = p.y - eu.y + y }) end end
        end
      end
      menorLvl, menorHp = math.min(menorLvl, Pala.lvlAliado(c:getName()) or 9999), math.min(menorHp, c:getHealthPercent())
      if not Pala.aguenta(c:getName()) then aguentam = false end
    end
    if (c == target or c:isMonster() and not ehPlayer) and c:getHealthPercent() > 0 then -- brigando com player, so ele conta como alvo
      local p = c:getPosition()
      local x, y = p.x - eu.x, p.y - eu.y
      if math.abs(x) <= 7 and math.abs(y) <= 7 then
        local tile = g_map.getTile(p)
        if not tile or tile:canShoot() then table.insert(mobs, { x = x, y = y, nome = c:getName():lower() }) end
      end
    end
  end
  local area = cfg.area and not (cfg.antiRed and stranger)
  if revide then area = cfg.area and not Pala.temInocente() end -- com alguem sem caveira na tela, so magia no alvo
  -- saindo da hunt (ajudar, voltar, trocar): um golpe em char meu da PZ lock e a nave fica 40 s parada na porta
  if area and #aliados > 0 and Pala.naveSaindo() then area = false end
  local reserva = final and 0 or Pala.reserva()
  -- player tambem e medido: a magia que mais tira vida de player no meu level fica sendo a escolhida
  local monstro = ehPlayer and "@player" or target:getName():lower()
  quemApanha = ehPlayer and target:getName():lower() or nil
  local un = monstro and escala(monstro) or 100
  local economia = manapercent() < 35 and not final and not revide -- mana baixa: vale o dano por mana
  -- area com aliado dentro: so depois de provar que nao machuca. Fora da party daria skull; level muito maior mataria no teste
  local estadoArea = #aliados == 0 and "ok" or (not todosParty or menorLvl < 9999 and lvl() > menorLvl * 2) and "fere" or Pala.areaNave()
  -- voce liberou: solta mesmo acertando os seus, desde que todos estejam na party e com vida para aguentar
  if #aliados > 0 and cfg.naveForcar and todosParty and not (menorLvl < 9999 and lvl() > menorLvl * 2) then
    estadoArea = menorHp >= cfg.naveForcarHp and aguentam and "ok" or "fere"
  end
  -- brigando com player, NUNCA acerta os seus: o exori gran do EK tirava 2000 de mana de cada mage encostado
  if (ehPlayer or Pala.revidando()) and #aliados > 0 then estadoArea = "fere" end
  local mago = v.mago and not final
  -- elemento: nunca usa o que o bicho nao sente. Vale a tabela do Tibia e o que ja foi medido aqui (exori flam deu 0? nada de fogo nele)
  local function sente(nome, el)
    if ehPlayer or not el then return true end
    return Pala.fraqueza(nome, el) > 0.15 and not aprendiImune(nome, el)
  end
  local vulneraveis = {}
  local function mobsDe(words) -- so conta na area quem toma dano dela
    local el = Pala.elemento(words)
    if ehPlayer or not el then return mobs end
    if not vulneraveis[el] then
      local l = {}
      for _, m in ipairs(mobs) do if sente(m.nome, el) then table.insert(l, m) end end
      vulneraveis[el] = l
    end
    return vulneraveis[el]
  end
  local correndoCaca = not ehPlayer and Pala.cacaCorre() -- atras do player: virar de lado para soltar a magia faria o char parar
  local maior = v.mago and Pala.maiorArea(function(w) return not sente(monstro, Pala.elemento(w)) end) or nil

  local function melhor(lista, soSoma)
    local escolha
    for _, words in ipairs(lista) do
      local s = SPELLS[words]
      -- a mana do mago tambem e a vida dele (utamo): as magias caras deixam sempre 25% de sobra (30% na nave, que leva dano dos dois lados)
      local cara = mago and s.mana > maxmana() * 0.15 and mana() - s.mana < maxmana() * (Pala.naveOn() and 0.3 or 0.25)
      -- as gigantes do 300+ custam de 25% a 50% da mana: so com sobra, para nao faltar para as que rendem mais por mana
      if mago and s.mana > maxmana() * 0.25 and manapercent() < 80 and words ~= maior then cara = true end
      if RUINS[words] then cara = true end
      if not s.forma and not sente(monstro, Pala.elemento(words)) then cara = true end
      -- em player: nada que gaste mais de 8% da mana abaixo de 60%. O utamo segura o golpe dele com essa mana
      if mago and ehPlayer and not final and s.mana > maxmana() * 0.08 and manapercent() < 60 then cara = true end
      -- exori ico e exori hur sao fracos: no level 90+ o EK espera o exori gran e o prime (o hur so de longe)
      local fraca = ehPlayer and lvl() >= 90 and (words == "exori ico" or words == "exori hur" and dist <= 1)
      if (not soSoma or s.gcd == 0) and not cara and not fraca and Pala.canCast(words, reserva) and not (s.gcd == 0 and economia) then
        local alvos, lado, comAliado = 0, nil, 0
        if s.forma then
          local teste = estadoArea == "testar" and s.mana <= 250 and menorHp >= 70
          if area then alvos, lado, comAliado = acertos(s.forma, mobsDe(words), aliados, estadoArea == "ok" or teste, teste) end
          if alvos < (ehPlayer and 1 or cfg.minMobs) or correndoCaca and lado and lado ~= player:getDirection() then alvos = 0 end
          if words == maior and alvos == 1 and not ehPlayer and manapercent() < 80 then alvos = 0 end -- cara demais para um bicho so
        elseif dist <= s.r then alvos = 1 end
        if alvos > 0 then
          local nota = valor(monstro, words, ehPlayer and 1 or alvos, un) -- em player so conta o dano nele, nao nos bichos em volta
          if economia then nota = nota / math.sqrt(s.mana) end
          if estadoArea == "testar" and (comAliado or 0) > 0 then nota = nota * 10 end -- o teste vem primeiro
          if not escolha or nota > escolha.nota then escolha = { words = words, nota = nota, alvos = alvos, lado = lado, comAliado = comAliado } end
        end
      end
    end
    return escolha
  end

  -- 1) magias que somam: saem antes da que trava o grupo
  local soRuna = ehPlayer and v.mago and not final and Pala.cercoLigado() and itemAmount(3155) + itemAmount(3150) > 0
  local e = not soRuna and (melhor(v.ataque, true) or melhor(v.especial, true))
  if e and usar(e, monstro, reserva) then return end

  -- 2) grupo de ataque: magia contra runa, ganha quem bate mais em 2 segundos
  if Pala.recarga(1) >= 1 and not Pala.cercoQuer(target) and not Pala.comboEspera(target) then
    e = not soRuna and melhor(v.ataque) or nil
    local peso, r = PESO_RUNA[cfg.voc] or 1, nil
    for _, x in ipairs(RUNAS) do
      if (x.area and cfg.runaArea and area or not x.area and (cfg.runa or final or revide)) and lvl() >= x.lvl and itemAmount(x.id) > 0 and sente(monstro, Pala.elemento(x.nome)) then
        local centro, n = target, 1
        if x.area then
          centro, n = Pala.melhorCentro(target)
          local cp = centro:getPosition()
          if estadoArea ~= "ok" then
            for _, a in ipairs(aliados) do
              if math.max(math.abs(eu.x + a.x - cp.x), math.abs(eu.y + a.y - cp.y)) <= 3 then n = 0 break end
            end
          end
        end
        if n > 0 then
          local f = monstro and cfg.aprender and ficha(monstro)
          local medido = f and f[x.nome] and f[x.nome].n >= 3
          local nota = (medido and f[x.nome].d or x.p * un * peso * (monstro and cfg.aprender and 1.25 or 1)) * n * 2000 / x.cd
          if not r or nota > r.nota then r = { runa = x, nota = nota, centro = centro, n = n } end
        end
      end
    end
    if r and (final and not r.runa.area or not e or r.nota > e.nota or economia) and Pala.useRune(r.runa.id, r.centro, r.runa.cd) then
      if ehPlayer then Pala.comboFoi() end
      if monstro and cfg.aprender then
        medirRuna({ words = r.runa.nome, monstro = ehPlayer and "@player" or r.centro:getName():lower(), quem = quemApanha, alvos = ehPlayer and 1 or r.n, t = now })
        proximo = now + 250
      end
      return
    end
    if e and usar(e, monstro, reserva) then if ehPlayer then Pala.comboFoi() end return end
  end

  -- 3) grupo especial, em paralelo
  e = not soRuna and melhor(v.especial)
  if e then usar(e, monstro, reserva) end
end)

-- o que ele ja descobriu sobre o monstro da vez
Pala.usarAba("Main")
Pala.titulo("Dano medido")
local quadro = Pala.texto("", "#d8d8de")
Pala.botao("Medir tudo de novo", function()
  cfg.dano[cfg.voc] = nil
  Pala.aviso("Medicoes apagadas. Ele vai testar as magias de novo.", "ok")
end)
local ultimo
macro(2000, function()
  local t = Pala.alvo()
  if t and t:isMonster() then ultimo = t:getName():lower() end
  local l = {}
  for words, r in pairs(ultimo and ficha(ultimo) or {}) do table.insert(l, { words = words, d = r.d, n = r.n }) end
  if #l == 0 then return quadro:setText("Ataque um monstro\npara comecar a medir") end
  table.sort(l, function(a, b) return a.d > b.d end)
  local linhas = { ultimo .. " (por alvo)" }
  for i = 1, math.min(7, #l) do table.insert(linhas, l[i].words .. ": " .. math.floor(l[i].d) .. (l[i].n < 3 and " ?" or "")) end
  quadro:setText(table.concat(linhas, "\n"))
end)

-- alvo inteligente: distancia primeiro, vida como desempate
local semAlvo = {}
macro(250, function()
  if not cfg.alvoAuto or isInPz() or TargetBot.isOn() or g_game.isAttacking() then return end
  local best, bestScore
  for _, c in ipairs(getSpectators(false)) do
    if c:isMonster() and c:getHealthPercent() > 0 and (semAlvo[c:getId()] or 0) < now then
      local d = getDistanceBetween(pos(), c:getPosition())
      local score = d * 100 + c:getHealthPercent()
      if d <= 7 and (not bestScore or score < bestScore)
        and findPath(pos(), c:getPosition(), 10, { ignoreLastCreature = true, ignoreNonPathable = true, ignoreCreatures = true }) then
        best, bestScore = c, score
      end
    end
  end
  if best then
    semAlvo[best:getId()] = now + 1500 -- se o servidor recusar, tenta outro
    attack(best)
  end
end)
