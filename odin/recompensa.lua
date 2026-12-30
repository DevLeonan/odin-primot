-- RECOMPENSA DIARIA (30/12, pedido do dono): uma vez por dia cada char clica com o botao direito no aparelho "Recompensa Diaria" do templo.
-- O servidor escreve o nome em cima dele: se mudarem de lugar, o bot aprende o lugar novo pelo texto (nave/recompensa.json).
-- Quem ja esta no templo pega na hora. Quem esta cacando volta uma vez por dia so para isso; o lider espera os MCs dele pegarem.
local ARQ = "/bot/" .. modules.game_bot.contentsPanel.config:getCurrentOption().text .. "/nave/recompensa.json"
local onde = { x = 2043, y = 2053, z = 7 } -- medido na tela em 30/12
if cfg.recompensa == nil then cfg.recompensa = true end
local function anota(t) Pala.arquivo("recompensa.txt", t) end
do
  local ok, t = pcall(function() return g_resources.fileExists(ARQ) and json.decode(g_resources.readFileContents(ARQ)) end)
  if ok and type(t) == "table" and tonumber(t.x) and tonumber(t.y) and tonumber(t.z) then onde = { x = t.x, y = t.y, z = t.z } end
end
local function texto(coisa, t)
  if type(t) ~= "string" or not t:lower():find("^recompensa di") then return end
  local function ver()
    local ok, p = pcall(function() return coisa:getPosition() end)
    if not ok or not p or p.x == 0xFFFF or p.z ~= 7 or getDistanceBetween(p, { x = 2047, y = 2050, z = 7 }) > 30 then return end -- so o do templo
    if p.x == onde.x and p.y == onde.y and p.z == onde.z then return end
    onde = { x = p.x, y = p.y, z = p.z }
    anota("o aparelho fica em " .. p.x .. "," .. p.y .. "," .. p.z)
    pcall(function() g_resources.writeFileContents(ARQ, json.encode(onde)) end)
  end
  schedule(20, ver)
end
if onAnimatedText then onAnimatedText(texto) end
if onStaticText then onStaticText(texto) end

-- o servidor libera de novo 24 h depois de pegar, e diz quanto falta: "Aguarde 23 horas, 4 minutos e 38 segundos" (30/12)
local function espera(t)
  local l = t:lower()
  local h, m, s = tonumber(l:match("(%d+)%s*hora")), tonumber(l:match("(%d+)%s*minuto")), tonumber(l:match("(%d+)%s*segundo"))
  if h or m or s then return math.min(93600, (h or 0) * 3600 + (m or 0) * 60 + (s or 0) + 60) end
end
local S -- { t, f = "indo" | "clicou", n, em, ouvi }
local depois = 0 -- nao tenta antes disso
local function falta() return cfg.recompensa and os.time() >= (tonumber(cfg.recompVolta) or 0) end
function Pala.recompensaFalta() return falta() or nil end
function Pala.recompensaAnda() return S ~= nil end -- nave.lua: o MC para de seguir enquanto pega
local function ocupado()
  return hppercent() <= 0 or isInFight() or Pala.questAtiva() or cfg.questId or Pala.pvpAtivo() or Pala.revidando() or Pala.cacaAtiva() or type(cfg.caca) == "table" or Pala.socorroAjudando()
    or Pala.bossando() or Pala.medindo() or Pala.explorando() or Pala.comprandoStamina() or Pala.recarregando or Pala.tradeAberto and Pala.tradeAberto() or #Pala.teclasDeAndar() > 0
end
local function fim(motivo, ok, volta)
  if Pala.donoDoPasso() == "recompensa" then Pala.pararPassos() end
  S = nil
  if volta then cfg.recompVolta = os.time() + volta end
  if ok then cfg.recompPega = cfg.recompVolta end
  depois = now + 60000
  anota(motivo)
  saveConfig()
end
-- o que o servidor responde ao clique
onTextMessage(function(_, t)
  if not S or not S.em or now - S.em > 3000 or type(t) ~= "string" then return end
  local l = t:lower()
  if l:find("hitpoints") or l:find("^you see") or l:find("experience") or l:find("mana") and l:find("lose") then return end
  if #(S.ouvi or "") < 400 then S.ouvi = (S.ouvi and S.ouvi .. " | " or "") .. t:sub(1, 160) end
  if l:find("not possible") or l:find("cannot") or l:find("no way") or l:find("far away") or l:find("exhausted") then return end
  local premio = l:find("recompensa") or l:find("reward") or l:find("di[a\225]ri")
  local ja = l:find("^voc[e\234] j[a\225]") or l:find(" j[a\225] ") or l:find("already") or l:find("amanh") or l:find("aguard") or l:find("volte") or l:find("espere") or l:find("wait")
  if ja and (premio or l:find("hor") or l:find("dia") or l:find("hour") or l:find("already")) then S.res = "ja"
  elseif premio or l:find("parab") or l:find("ganhou") or l:find("recebeu") or l:find("received") then S.res = S.res or "ok" end
end)
local function vizinho() -- o quadrado livre encostado nele, mais perto de mim
  local p, m, d = pos(), nil, nil
  for x = -1, 1 do for y = -1, 1 do
    local q = { x = onde.x + x, y = onde.y + y, z = onde.z }
    local t = (x ~= 0 or y ~= 0) and g_map.getTile(q)
    if t and t:isWalkable(true) then
      local e = getDistanceBetween(p, q)
      if e == 0 or findPath(p, q, 40, { ignoreNonPathable = true, precision = 0, ignoreCreatures = true }) then if not d or e < d then m, d = q, e end end
    end
  end end
  return m
end
local function clicar()
  local tile = g_map.getTile(onde)
  local c = tile and tile:getTopUseThing()
  if not c or c:isCreature() then return false end
  S.em, S.n, S.id = now, S.n + 1, c:getId()
  Pala.usoDoBugmap = now -- nao e passagem: ninguem repete isto atras de mim
  g_game.use(c)
  return true
end
-- alguem da minha nave ainda vai pegar? O lider espera, no maximo 40 s por ida
local esperaDe
function Pala.recompensaSegura()
  if not cfg.recompensa or not Pala.noTemplo() or Pala.cacaAtiva() or Pala.pvpAtivo() then esperaDe = nil return false end
  local alguem = S ~= nil or falta() and now >= depois and not ocupado()
  if not alguem and not Pala.naveMC() then
    for _, s in ipairs(Pala.naveEstados()) do
      if s.rec and s.pz and s.pos and s.pos.z == 7 and getDistanceBetween(s.pos, { x = 2047, y = 2050, z = 7 }) <= 30 then alguem = true end
    end
  end
  if not alguem then esperaDe = nil return false end
  if not esperaDe or now - esperaDe > 300000 then esperaDe = now end
  return now - esperaDe < 40000
end
local vista, viagemEm = nil, 0
-- MC: so enquanto o lider esta parado no templo. Ele saiu andando: larga e vai atras, a recompensa fica para a proxima
local lidP, lidDesde = nil, now
local function liderParado()
  if not Pala.naveMC() then return true end
  local L = Pala.naveLider()
  if not L or not L.pos or not Pala.naveLiderTemplo() then lidP = nil return false end
  if not lidP or lidP.z ~= L.pos.z or getDistanceBetween(lidP, L.pos) > 4 and not L.rec then lidP, lidDesde = { x = L.pos.x, y = L.pos.y, z = L.pos.z }, now end
  return now - lidDesde > 1500
end
macro(300, function()
  local parado = (S or falta() and now >= depois) and liderParado()
  if S and not parado then S = nil depois = now + 60000 if Pala.donoDoPasso() == "recompensa" then Pala.pararPassos() end return end
  if S then
    if ocupado() then S = nil depois = now + 20000 return end
    if not Pala.noTemplo() then return fim("sai do templo antes de pegar") end
    if S.em then
      if S.res and now - S.em > 700 then
        Pala.aviso(S.res == "ok" and "RECOMPENSA DIARIA: peguei!" or "Recompensa diaria: ja estava pega.", "ok")
        return fim((S.res == "ok" and "PEGUEI" or "ja estava pega") .. " (item " .. tostring(S.id) .. "): " .. tostring(S.ouvi), true, S.res == "ja" and espera(S.ouvi or "") or S.res == "ok" and 86460 or 4 * 3600)
      end
      if now - S.em < 2500 then return end
      S.em = nil
      if S.n >= 3 then return fim("cliquei " .. S.n .. " vezes no item " .. tostring(S.id) .. " e nao entendi a resposta: " .. tostring(S.ouvi), false, 3 * 3600) end
    end
    if now - S.t > 30000 then return fim("nao cheguei nele em 30 s", false, 1800) end
    if getDistanceBetween(pos(), onde) <= 1 then
      if Pala.donoDoPasso() == "recompensa" then Pala.pararPassos() end
      if player:isWalking() then return end
      if not clicar() then return fim("nao achei o aparelho em " .. onde.x .. "," .. onde.y, false, 3600) end
      return
    end
    if now - (S.passo or -1e9) < 500 then return end
    S.passo = now
    local q = vizinho()
    if not q then return fim("sem caminho ate ele", false, 1800) end
    return Pala.liso(q, { prec = 0, dono = "recompensa", raio = 40, tent = { { pisoLimpo = true }, {}, { ignoreCreatures = true } } })
  end
  if not falta() or now < depois or ocupado() then vista = nil return end
  if Pala.noTemplo() and isInPz() and parado then
    vista = vista or now
    if now - vista < 1500 then return end -- acabou de chegar
    if not (Pala.naveMC() or Pala.cacando() or cfg.afk) then return end -- parado por voce, sem nada automatico: nao mexe
    S = { t = now, n = 0 }
    if g_game.isFollowing() then g_game.cancelFollow() end
    return
  end
  vista = nil
  -- cacando: quem decide volta uma vez por dia so para isto
  if Pala.naveMC() or not Pala.cacando() or Pala.viagem() or now < 600000 and now - viagemEm < 0 then return end
  if viagemEm == 0 then viagemEm = now + 600000 return end -- 10 min depois de ligar
  if now < viagemEm then return end
  viagemEm = now + 6 * 3600000
  Pala.voltarTemplo("recompensa diaria", "cave")
end)
function Pala.recompensaBotao() return not cfg.recompensa and "RECOMPENSA DIARIA: DESLIGADA" or os.time() < (tonumber(cfg.recompPega) or 0) and "RECOMPENSA DIARIA: PEGA" or "RECOMPENSA DIARIA: FALTA PEGAR" end
function Pala.recompensaClique()
  cfg.recompensa = not cfg.recompensa
  Pala.aviso(cfg.recompensa and "Recompensa diaria ligada: pega uma vez por dia." or "Recompensa diaria desligada.", "ok")
  saveConfig()
end
function Pala.recompensaAgora() cfg.recompPega, cfg.recompVolta, depois = nil, nil, 0 end -- ordem remota
