-- PILOTO AUTOMATICO: troca de cave por level, reset, vigia contra travamento, stamina e PK
Pala.usarAba("Cave")
Pala.titulo("Piloto automatico", true)
Pala.switch("autoCave", "Melhor hunt sozinho", "Escolhe a hunt que mais rende e FICA nela. So troca se matarem voce ou se o seu level liberar uma melhor")
Pala.switch("vigia", "Destravar sozinho", "20 s sem andar nem matar: procura outro ponto. 1 min e meio: volta ao templo e refaz o caminho")
Pala.switch("voltaStamina", "Parar sem stamina")
Pala.slider("voltaStaminaH", "Stamina minima: %d h", 1, 41)
Pala.slider("limiteMortes", "Limite: %d mortes para o mesmo player", 0, 10)
Pala.slider("limitePausa", "Depois do limite, esperar %d min a cada morte", 0, 30)
Pala.titulo("Aviso de player")
Pala.switch("pkAlarme", "Alarme: fui atacado")
Pala.switch("playerAlarme", "Alarme: player")

local function selecionada() return storage._configs.cavebot_configs.selected end

function Pala.escolherCave()
  local nova = Pala.melhorCave()
  if nova and nova ~= selecionada() then
    local pk = Pala.huntComPk(selecionada())
    Pala.aviso(pk and "PK em " .. selecionada() .. ": indo para " .. nova .. "." or "Level " .. lvl() .. ": mudando para a cave " .. nova .. ".")
    Pala.arquivo("piloto.txt", (pk and "PK em " or "saindo de ") .. selecionada() .. ": hunt agora e " .. nova)
    if not pk and Pala.huntSaiu then Pala.huntSaiu(selecionada(), nova) end
    CaveBot.setCurrentProfile(nova)
    CaveBot.setOff()
    Pala.huntEscolhida()
  end
end

-- ---------------------------------------------------------------- volta ao templo
-- depois: "parar", "cave" (refaz o caminho) ou "reset"
local tarefa
function Pala.voltando() return tarefa ~= nil end
function Pala.motivoVolta() return tarefa and tarefa.motivo or nil end
-- por que parou: aparece no botao MENU da tela
local function parouPor(m)
  m = tostring(m or "")
  cfg.motivoParada = (m:find("^botao") or m == "menu" or m == "cancelado por voce") and "voce parou" or m
end
local autoAntes = cfg.autoCave
macro(1000, function() if cfg.autoCave and not autoAntes then if now - (Pala.autoPorTask or -1e9) > 3000 then cfg.insistir = nil end Pala.escolherDeNovo() end autoAntes = cfg.autoCave end) -- voce ligou o automatico, ou acabou um teste
macro(1000, function() if cfg.motivoParada and Pala.cacando() then cfg.motivoParada = nil end end)
function Pala.largarVolta() if tarefa then tarefa = nil Pala.naoIrTemplo() end end
function Pala.viagemMudar(d) if tarefa then tarefa.depois = d end end -- cofre.lua: ja estou indo ao templo, so muda o que faco la
function Pala.viagem() return tarefa and tarefa.depois or Pala.indo() and "cave" or nil end

-- ---------------------------------------------------------------- parar de verdade
-- CaveBot, ida ate a hunt, volta ao templo, guarda e medicoes: tudo que faz o char andar sozinho
function Pala.cacando() return CaveBot.isOn() or Pala.indo() or tarefa ~= nil end
function Pala.pararCave(motivo)
  Pala.parouCaveEm = now
  tarefa = nil
  Pala.cancelarIda()
  Pala.naoIrTemplo()
  if Pala.medindo() then Pala.medirParar("parada por voce") end
  if Pala.explorando() then Pala.explorarParar("parada por voce") end
  if Pala.bossando() then Pala.bossParar("parada por voce") end
  if type(cfg.caca) == "table" and Pala.pararCaca then cfg.caca.tinha = false -- tambem na espera: senao ela voltava sozinha 20 s depois
    Pala.pararCaca("parada por voce") end
  if Pala.cacaSemRetorno then Pala.cacaSemRetorno() end -- PARAR e parar: nem voltar ao templo sozinho
  cfg.querCacar, cfg.retomar = false, nil
  parouPor(motivo)
  CaveBot.setOff()
  g_game.stop()
  Pala.arquivo("piloto.txt", "PARADO: " .. tostring(motivo))
  Pala.aviso("CaveBot PARADO. So volta quando voce ligar.")
  saveConfig()
end
function Pala.pararTudo()
  Pala.parouTudoEm = now
  Pala.pararCave("botao PARAR TUDO")
  TargetBot.setOff()
  g_game.cancelAttackAndFollow()
  if Pala.naveMC() then
    cfg.naveAceita, cfg.naveParouEm = false, os.time() -- so quem parou agora ha pouco atende o chamado do lider
    Pala.refresh("naveAceita")
    Pala.aviso("PARADO e fora da nave. Para voltar: aba Nave, Este char participa.")
  else Pala.aviso("TUDO PARADO. Cura e potion continuam.") end
end

-- voce esta mexendo neste client? (mouse ou teclas de andar)
local mouseAntes, mexeuEm = "", now
macro(200, function()
  local ok, m = pcall(function() local p = g_window.getMousePosition() return p.x .. "," .. p.y end)
  local teclas = Pala.teclasDeAndar and #Pala.teclasDeAndar() > 0
  if ok and m ~= mouseAntes then mouseAntes, mexeuEm = m, now end
  if teclas then mexeuEm = now end
end).palaTrava = true
function Pala.usando(ms) return now - mexeuEm < ms end

-- andou com as teclas durante a ida ou a volta: voce assumiu, o bot larga
local soltas, apertouEm = false, nil
macro(100, function()
  if CaveBot.isOn() or not (Pala.indo() or tarefa) then soltas, apertouEm = false, nil return end
  if #Pala.teclasDeAndar() == 0 then soltas, apertouEm = true, nil return end
  if not soltas then return end
  apertouEm = apertouEm or now
  if now - apertouEm > 350 then Pala.pararCave("voce andou com as teclas") end
end)

function Pala.voltarTemplo(motivo, depois)
  if tarefa or Pala.indo() then return end
  tarefa = { motivo = motivo, depois = depois, t = now, fala = 0, resets = 0 }
  CaveBot.setOff() -- o TargetBot continua, para limpar o que estiver atacando
  Pala.aviso("Voltando ao templo: " .. motivo .. ".")
  Pala.arquivo("piloto.txt", "volta ao templo: " .. motivo .. " -> " .. depois)
end

macro(500, function()
  if not tarefa then return end
  if hppercent() <= 0 then tarefa = nil return end

  if tarefa.depois == "stamina" and (tarefa.chegou or Pala.noTemplo()) then -- a alavanca fica no andar de baixo, fora do "templo"
    tarefa.chegou = true
    if Pala.comprarStamina() then tarefa.depois, tarefa.fala = "cave", 0 end
    return
  end
  if not Pala.noTemplo() then
    if now - tarefa.t > 300000 then
      tarefa = nil
      CaveBot.setOn()
      return Pala.aviso("Nao consegui sair da luta em 5 min. Continuando a hunt.")
    end
    -- o !templo so funciona fora de luta
    Pala.segurarVenda(6000)
    local pressa = tarefa.motivo:find("^cacando") ~= nil -- alguem precisa de mim: corre ja para a PZ da entrada, sem esperar a luta com os bichos passar
    if isInFight() and not isInPz() and now - tarefa.t > (pressa and 0 or 3000) then
      local fugindo = Pala.recuar()
      if fugindo and TargetBot.isOn() then TargetBot.setOff() elseif not fugindo and TargetBot.isOff() then TargetBot.setOn() end
    end
    if (not isInFight() or isInPz()) and now - tarefa.fala > (pressa and 2500 or 5000) and not Pala.naveEsperar() then
      tarefa.fala = now
      say("!templo")
    end
    return
  end

  if tarefa.motivo:find("^cacando") then Pala.arquivo("piloto.txt", "sai da hunt em " .. math.floor((now - tarefa.t) / 1000) .. " s") end
  if tarefa.depois == "reset" then
    if lvl() < 1000 then -- resetou
      tarefa = nil
      if cfg.afk then Pala.iniciarIda("depois do reset") end
    elseif tarefa.resets >= 3 then
      tarefa = nil
      cfg.autoReset = false
      Pala.refresh("autoReset")
      Pala.aviso("O servidor nao aceitou o !reset. Confira com !checkreset e o numero de resets no slider.")
    elseif now - tarefa.fala > 4000 then
      tarefa.fala, tarefa.resets = now, tarefa.resets + 1
      say("!reset")
    end
  elseif tarefa.depois == "cofre" then if Pala.cofreAcabou() then tarefa.depois = "cave" end -- cofre.lua: passando boss coins
  elseif tarefa.depois == "cave" then
    tarefa = nil
    Pala.iniciarIda("piloto")
  elseif tarefa.depois == "quest" then tarefa = nil CaveBot.setOff() -- quest.lua continua daqui
  elseif tarefa.depois == "boss" then tarefa = nil -- boss.lua continua daqui
  elseif tarefa.depois == "caca" then tarefa = nil -- cacar.lua decide para onde ir
  else
    cfg.querCacar = false
    parouPor(tarefa.motivo)
    Pala.aviso("No templo. Motivo: " .. tarefa.motivo .. ".")
    playSound("/sounds/magnum.ogg")
    tarefa = nil
  end
end)

-- o bot recarregou no meio de uma viagem: continua de onde parou
schedule(3000, function()
  local r = cfg.retomar
  cfg.retomar = nil
  -- mandaram cacar e o CaveBot carregou desligado: a viagem foi cortada no meio
  if type(r) ~= "table" and cfg.querCacar and CaveBot.isOff() and cfg.rotas[selecionada()] then r = { t = os.time(), depois = "cave" } end
  if type(r) ~= "table" or os.time() - r.t > 90 or not cfg.afk or Pala.naveMC() or Pala.cacando() or Pala.medindo() or Pala.bossando() or hppercent() <= 0 then return end -- boss.lua retoma a rodada dele
  Pala.arquivo("piloto.txt", "recarregou no meio da viagem: continuando")
  if r.depois == "cave" and Pala.noTemplo() then Pala.iniciarIda("retomando") else Pala.voltarTemplo("retomando a viagem", r.depois) end
end)

-- ---------------------------------------------------------------- ponto do caminho que o servidor recusa
-- O CaveBot original tenta 100 vezes o mesmo quadrado antes de desistir (mais de 1 min parado).
-- Aqui: 1,5 s sem sair do lugar e perto do ponto, conta como chegou; longe, da um passo para o lado; 4 s, vai para o proximo.
-- a acao seguinte da cave tambem e andar?
local function proximoEAndar()
  local l = CaveBot.actionList
  local w = l and l:getFocusedChild()
  if not w then return false end
  local i = l:getChildIndex(w) + 1
  local n = l:getChildByIndex(i > l:getChildCount() and 1 or i)
  if not n or n.action ~= "goto" then return false end
  local z = tostring(n.value):match("%d+%s*,%s*%d+%s*,%s*(%d+)")
  return tonumber(z) == posz()
end
-- o TargetBot segurou a cave: para de andar. Ele solta e segura varias vezes por segundo quando junta bicho, entao espera um pouco
function Pala.segurarCave()
  if Pala.donoDoPasso() == "cave" and now - (Pala.caveLivreEm or 0) > 220 then Pala.pararPassos() end
end
function Pala.destravarGoto(original)
  local ultimo, desde, chamou, lados, ponto, tent = nil, 0, 0, 0, nil, 0
  return function(value, retries, prev)
    local p = pos()
    if not ultimo or p.x ~= ultimo.x or p.y ~= ultimo.y or p.z ~= ultimo.z or now - chamou > 1200 or ponto ~= value then
      ultimo, desde, lados, ponto = p, now, 0, value -- andou, mudou de ponto ou estava lutando: comeca a contar de novo
    end
    chamou = now
    local parado = now - desde
    do
      local x, y, z = value:match("(%d+)%s*,%s*(%d+)%s*,%s*(%d+)")
      if x then Pala.querIr = { x = tonumber(x), y = tonumber(y), z = tonumber(z), t = now } end
    end
    if parado == 0 then tent = 0 end
    -- anda liso: o caminho inteiro de uma vez, e emenda no proximo ponto antes de parar
    do
      local x, y, z = value:match("(%d+)%s*,%s*(%d+)%s*,%s*(%d+)")
      local q = x and { x = tonumber(x), y = tonumber(y), z = tonumber(z) }
      local cor = q and q.z == p.z and g_map.getMinimapColor(q)
      if cor and not (cor >= 210 and cor <= 213) then
        local d = math.max(math.abs(q.x - p.x), math.abs(q.y - p.y))
        local segue = proximoEAndar()
        if d <= 1 and (segue or not Pala.andando()) then ultimo = nil return true end
        if segue and d <= 5 and Pala.donoDoPasso() == "cave" and Pala.tempoFalta() < Pala.idaVolta() + 120 then ultimo = nil return true end
        if d <= 45 and parado < 1500 and Pala.liso(q, { prec = 1, fixo = true, raio = 45, dono = "cave", tent = { { pisoLimpo = true }, {} } }) then return "retry" end
      end
    end
    tent = tent + 1
    if parado >= 1500 then
      local x, y, z = value:match("(%d+)%s*,%s*(%d+)%s*,%s*(%d+)")
      x, y, z = tonumber(x), tonumber(y), tonumber(z)
      if x and z == p.z and math.max(math.abs(x - p.x), math.abs(y - p.y)) <= 2 then
        local cor = g_map.getMinimapColor({ x = x, y = y, z = z })
        if cor < 210 or cor > 213 then ultimo = nil return true end -- escada precisa do passo exato
      end
      if parado >= 4000 then
        ultimo = nil
        Pala.arquivo("piloto.txt", "ponto " .. value .. " nao deu a partir de " .. p.x .. "," .. p.y .. "," .. p.z .. ": fui para o proximo")
        return false
      end
      if parado >= 1500 + lados * 600 then
        lados = lados + 1
        local dirs = { 0, 2, 1, 3 }
        local d = dirs[(lados + math.random(0, 3)) % 4 + 1]
        local v = ({ [0] = { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 } })[d]
        local tile = g_map.getTile({ x = p.x + v[1], y = p.y + v[2], z = p.z })
        if tile and tile:isWalkable() and not Pala.corEscada({ x = p.x + v[1], y = p.y + v[2], z = p.z }) then
          g_game.walk(d, false)
          CaveBot.delay(350)
          return "retry"
        end
      end
    end
    return original(value, math.min(retries, tent), prev)
  end
end
schedule(1500, function()
  local a = CaveBot and CaveBot.Actions and CaveBot.Actions["goto"]
  if a and not a.odin then a.odin = true a.callback = Pala.destravarGoto(a.callback) end
end)

-- ---------------------------------------------------------------- decisoes durante a hunt
local ultimaPos, paradoDesde, killsVistos, tentou = nil, now, 0, false
local trocaPara, trocaEm = nil, 0
local travou = { n = 0 } -- vezes seguidas que travei na mesma hunt sem matar nada
macro(1000, function()
  if tarefa or Pala.indo() or Pala.medindo() or Pala.cacaAtiva() or CaveBot.isOff() or Pala.noTemplo() or Pala.revidando() or Pala.emPvp then
    ultimaPos, paradoDesde, tentou = nil, now, false
    return
  end
  local temRota = cfg.afk and cfg.rotas[selecionada()] ~= nil

  if cfg.autoReset and cfg.afk and cfg.resets < 30 and lvl() >= Pala.levelReset() then
    return Pala.voltarTemplo("hora do reset " .. cfg.resets + 1, "reset")
  end
  if cfg.staminaAuto and cfg.afk and Pala.staminaPrecisa() then return Pala.voltarTemplo("stamina abaixo de " .. cfg.staminaMin .. "h", "stamina") end
  if cfg.voltaStamina and stamina() < cfg.voltaStaminaH * 60 then
    return Pala.voltarTemplo("stamina abaixo de " .. cfg.voltaStaminaH .. "h", "parar")
  end
  -- so troca se a outra continuar melhor por 20 s: logo depois de recarregar os outros chars ainda nao apareceram e a hunt deles parece livre
  local outra = cfg.autoCave and cfg.afk and Pala.melhorCave() or nil
  if not outra or outra == selecionada() then trocaPara = nil
  elseif outra ~= trocaPara then trocaPara, trocaEm = outra, now
  elseif now - trocaEm >= (os.time() - (tonumber(cfg.huntLivre) or 0) < 300 and Pala.taskPendentes and Pala.taskPendentes(selecionada()) ~= nil and 6000 or 60000) then -- acabou uma task aqui: sai logo
    trocaPara = nil
    return Pala.voltarTemplo("melhor hunt agora: " .. outra, "cave")
  end

  -- progride com o level: liberou hunt que nunca pisei, testa logo (uma a cada 15 min); as fortes demais de antes, uma por hora.
  -- O que um char mede vale para os outros: a nave so testa o que ninguem mediu ou o que era demais para um char sozinho
  if cfg.autoCave and cfg.afk and cfg.testarHunts and not cfg.modoTask and not Pala.cacaAlvo() and not Pala.naveMC() and os.time() - cfg.testeEm > 900 then
    local t = Pala.huntsParaTestar()[1]
    if t and Pala.huntNova(t.nome) then return Pala.testarHunts(1) end -- so a que o level acabou de liberar: o resto fica no botao TESTAR
  end

  -- vigia
  local p = pos()
  if not ultimaPos or p.x ~= ultimaPos.x or p.y ~= ultimaPos.y or p.z ~= ultimaPos.z or (Pala.kills or 0) ~= killsVistos then
    ultimaPos, killsVistos, paradoDesde, tentou = p, Pala.kills or 0, now, false
    return
  end
  if not cfg.vigia then return end
  local parado = now - paradoDesde
  if parado >= 90000 then
    paradoDesde = now
    local h, k = selecionada(), Pala.kills or 0
    if travou.h ~= h or travou.k ~= k then travou = { h = h, k = k, n = 0 } end
    travou.n = travou.n + 1
    if travou.n >= 3 and temRota then travou = { n = 0 } Pala.huntMarcarVazia(h) end -- 3 vezes no mesmo lugar: insistir nao adianta
    Pala.voltarTemplo("travado em " .. p.x .. "," .. p.y .. "," .. p.z, temRota and "cave" or "parar")
  elseif parado >= 20000 and not tentou then
    tentou = true
    Pala.arquivo("piloto.txt", "parado 20 s em " .. p.x .. "," .. p.y .. "," .. p.z .. ", procurando outro ponto")
    g_game.cancelAttackAndFollow()
    CaveBot.gotoNextWaypointInRange()
  end
end)

-- ---------------------------------------------------------------- guarda
-- Voce mandou cacar (cfg.querCacar) e o char ficou parado por qualquer motivo: religa sozinho, sem limite de tentativas.
-- So desiste quando a parada foi de proposito: voce desligou o CaveBot, pausou, cancelou, ou passou do limite de mortes.
-- sala da entrada, em andar que a cave nao usa: volta para dentro em 3 s
local foraDesde, reentrou = nil, -1e9
macro(500, function()
  if CaveBot.isOff() or Pala.naveMC() or tarefa ~= nil or Pala.indo() or Pala.medindo() or hppercent() <= 0 or Pala.revidando() or Pala.cacaAtiva() or Pala.noTemplo() then foraDesde = nil return end
  local z, usa, tem = posz(), false, false
  for _, w in ipairs(CaveBot.actionList and CaveBot.actionList:getChildren() or {}) do
    local q = w.action == "goto" and tostring(w.value):match("^%s*%d+%s*,%s*%d+%s*,%s*(%d+)")
    if q then tem = true if tonumber(q) == z then usa = true break end end
  end
  if usa or not tem then foraDesde = nil return end
  foraDesde = foraDesde or now
  if now - foraDesde < 1200 or now - reentrou < 8000 then return end
  reentrou, foraDesde = now, nil
  if Pala.reentrar() then Pala.arquivo("piloto.txt", "sai da cave sem querer em " .. posx() .. "," .. posy() .. "," .. z .. ": entrando de novo") end
end)

local avisouGuarda = false
local caveAntes, offDesde, tentativa, ultimaKill, killsAntes = nil, nil, 0, now, -1
local viuBicho, semMatar = now, {} -- ultima vez que tive alvo; quantas vezes seguidas sai de cada hunt sem matar
macro(1000, function()
  if Pala.naveMC() then caveAntes, offDesde = nil, nil return end -- na nave quem manda e o lider
  local ligado = CaveBot.isOn()
  local ocupado = tarefa ~= nil or Pala.indo() or Pala.medindo() or Pala.explorando() or Pala.cacaAtiva() or Pala.bossando()
    or Pala.cacaRetomando ~= nil and Pala.cacaRetomando() -- a caca acabou e eu ja vou voltar: nao foi voce que desligou
  if ligado and cfg.afk then cfg.querCacar = true end
  if caveAntes and not ligado and not ocupado and hppercent() > 0 and not modules.game_playerdeath.deathWindow then
    cfg.querCacar = false -- foi voce que desligou
    Pala.arquivo("piloto.txt", "CaveBot desligado a mao: guarda em espera")
  end
  caveAntes = ligado

  if ocupado or not cfg.afk or hppercent() <= 0 then offDesde, ultimaKill, viuBicho = nil, now, now return end
  if ligado then
    offDesde, tentativa, avisouGuarda = nil, 0, false
    -- ligado em outra area protegida (loja, treino, entrada de hunt) e parado: vai pelo templo
    if isInPz() and not Pala.noTemplo() and cfg.rotas[selecionada()] and standTime() > 30000 then -- acabou de chegar: da tempo de sair da entrada
      return Pala.voltarTemplo("CaveBot ligado fora da hunt", "cave")
    end
    -- andando mas sem matar nada por 8 min: caminho errado ou cave vazia
    if (Pala.kills or 0) ~= killsAntes then
      if killsAntes >= 0 then semMatar = {} end
      killsAntes, ultimaKill = Pala.kills or 0, now
    end
    if Pala.emPvp or Pala.revidando() then viuBicho, ultimaKill = now, now end -- briga nao e hunt vazia
    if Pala.alvo() or TargetBot.isOff() or isInPz() then viuBicho = now end
    if now - math.max(viuBicho, ultimaKill) > 240000 and cfg.rotas[selecionada()] then -- 4 min andando e nem um alvo: nao tem bicho aqui
      viuBicho, ultimaKill = now, now
      Pala.huntMarcarVazia(selecionada())
      return Pala.voltarTemplo("4 min sem achar bicho", "cave")
    end
    if now - ultimaKill > 480000 and cfg.rotas[selecionada()] then
      ultimaKill = now
      local h = selecionada()
      semMatar[h] = (semMatar[h] or 0) + 1
      if semMatar[h] >= 2 then semMatar[h] = nil Pala.huntMarcarVazia(h) end -- ja voltei uma vez e deu na mesma
      Pala.voltarTemplo("8 min sem matar nada", "cave")
    end
    return
  end
  if not cfg.querCacar or not cfg.rotas[selecionada()] then offDesde = nil return end
  if (tonumber(cfg.afkPausa) or 0) > os.time() then offDesde = nil return end -- pausa depois de muitas mortes. PARAR cancela de vez
  offDesde = offDesde or now
  if Pala.usando(45000) then -- voce esta neste client: nunca sai andando na sua frente
    if now - offDesde > 20000 and not avisouGuarda then
      avisouGuarda = true
      Pala.aviso("CaveBot parado. Clique em CaveBot para voltar a hunt.")
    end
    return
  end
  if now - offDesde < math.min(300, 20 + tentativa * 40) * 1000 then return end
  offDesde, tentativa = nil, tentativa + 1
  Pala.arquivo("piloto.txt", "guarda: parado em " .. posx() .. "," .. posy() .. "," .. posz() .. " (" .. tostring(Pala.motivoParada) .. "), religando, tentativa " .. tentativa)
  if tostring(Pala.motivoParada):find("travei") and tentativa >= 2 and not cfg.medir.ativo then -- 2 vezes sem conseguir entrar: esquece esta hunt por 3 h
    cfg.cheias[selecionada()] = os.time() + 10800
    Pala.arquivo("piloto.txt", "nao consigo entrar em " .. selecionada() .. ": evitada por 3 h")
  end
  if Pala.noTemplo() then Pala.iniciarIda("guarda") else Pala.voltarTemplo("retomando a hunt", "cave") end
end)

-- ---------------------------------------------------------------- players
-- quem estava me batendo na hora da morte (ou nos 30s antes)
function Pala.quemMeMatou()
  for _, c in ipairs(getSpectators(false)) do
    if c:isPlayer() and not c:isLocalPlayer() and not c:isPartyMember() and not Pala.daNave(c:getName()) and c:isTimedSquareVisible() then return c:getName() end
  end
  return Pala.ultimoPk and now - Pala.ultimoPk.t < 30000 and Pala.ultimoPk.nome or nil
end
Pala.agressores = {} -- nome -> ultima vez que me atacou
local avisados, ultimoSom = {}, 0
pcall(function() local c = getSoundChannel() if c then c:stop(0) end end) -- 02/01, pedido do dono: o som "Player Attack" saiu do bot inteiro. Fica so o aviso na tela. Ao carregar, cala o que estiver tocando
macro(500, function()
  if isInPz() then return end
  for _, c in ipairs(getSpectators(false)) do
    if c:isPlayer() and not c:isLocalPlayer() and not c:isPartyMember() and not Pala.daNave(c:getName()) then
      local nome = c:getName()
      if c:isTimedSquareVisible() then
        if not Pala.ultimoPk or Pala.ultimoPk.nome ~= nome or now - Pala.ultimoPk.t > 60000 then
          Pala.arquivo("pks.txt", nome .. " me atacou em " .. posx() .. "," .. posy() .. "," .. posz())
        end
        Pala.ultimoPk = { nome = nome, t = now }
        Pala.agressores[nome] = now
        if cfg.pkAlarme and now - ultimoSom > 8000 then
          ultimoSom = now
          g_window.flash()
          Pala.aviso("ATACADO por " .. nome .. "!", "perigo")
        end
      elseif cfg.playerAlarme and now - (avisados[nome] or -300000) > 300000 then
        avisados[nome] = now
        playSound("/sounds/Player_Detected.ogg")
        Pala.aviso("Player na tela: " .. nome)
      end
    end
  end
end)
