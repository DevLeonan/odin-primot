-- EXETA RES (29/12, pedido do dono): o Knight chama os bichos para ele o tempo todo, e se tiver bicho em cima de um mago vai ate la e chama na hora.
-- A magia pega quem esta COLADO no Knight (3x3) e so serve com gente junto: sozinho todo bicho ja esta nele, e ela so gastaria mana e a vez do utito.
-- Quem anda na mao manda: apertou uma tecla de andar, o bot para de andar na hora e so solta a magia de onde voce estiver
if cfg.exeta == nil then cfg.exeta = true end
if cfg.exetaIr == nil then cfg.exetaIr = true end
SPELLS["exeta res"] = SPELLS["exeta res"] or { lvl = 20, mana = 30, g = 3, cd = 2000 }
Pala.usarAba("Main")
Pala.titulo("Exeta res", true)
Pala.switch("exeta", "Exeta res (Knight)", "Com alguem da nave por perto, chama os bichos colados no Knight sempre que a magia recarrega")
Pala.switch("exetaIr", "Exeta: ir ate o mago", "Tem bicho colado num mago (ou no paladin): o Knight vai para o lugar que pega mais bichos dele e solta o exeta. Se voce estiver andando com as teclas, ele nao anda")
local EU = player:getName()
local LONGE = 7
local indo, teclaEm, parei = nil, -1e9, -1e9 -- indo = { t, q, quem }
local recusou = -1e9
onTextMessage(function(_, t) -- se este servidor nao deixar, nao fica gritando a toa
  if now - (Pala.exetaEm or -1e9) > 700 then return end
  t = t:lower()
  if t:find("vocation") or t:find("learn") or t:find("reset") and t:find("need") then recusou = now + 1800000 Pala.arquivo("piloto.txt", "exeta res recusado: " .. t:sub(1, 80)) end
end)
local function d2(a, b) return math.max(math.abs(a.x - b.x), math.abs(a.y - b.y)) end
local function olhar() -- bichos e aliados na tela, no meu andar
  local bichos, gente, z = {}, {}, posz()
  for _, c in ipairs(getSpectators(false)) do
    local p = c:getPosition()
    if p and p.z == z and c:getHealthPercent() > 0 then
      if c:isMonster() then bichos[#bichos + 1] = { x = p.x, y = p.y }
      elseif c:isPlayer() and not c:isLocalPlayer() and (Pala.daNave(c:getName()) or c:isPartyMember()) then
        local s = Pala.naveVivo(c:getName())
        local voc = s and s.voc
        if voc ~= "EK" then gente[#gente + 1] = { x = p.x, y = p.y, nome = c:getName(), peso = voc == "RP" and 2 or 4 } else gente[#gente + 1] = { x = p.x, y = p.y, nome = c:getName(), peso = 0 } end
      end
    end
  end
  return bichos, gente
end
local function pesar(bichos, gente) -- quanto vale chamar cada bicho: colado num mago vale muito mais
  local perigo = 0
  for _, b in ipairs(bichos) do
    b.n = 1
    for _, g in ipairs(gente) do if g.peso > 0 and d2(b, g) <= 1 then b.n = math.max(b.n, 1 + g.peso) b.quem = g.nome end end
    if b.quem then perigo = perigo + 1 end
  end
  return perigo
end
local function vale(q, bichos) local n, soltos = 0, 0 for _, b in ipairs(bichos) do if d2(b, q) <= 1 then n = n + b.n if b.quem then soltos = soltos + 1 end end end return n, soltos end
local function lugar(bichos, p) -- o quadrado livre que pega mais bichos dos magos, contando o quanto tenho que andar
  local melhor, nota
  local visto = {}
  for _, b in ipairs(bichos) do
    if b.quem then
      for dx = -1, 1 do for dy = -1, 1 do
        local q = { x = b.x + dx, y = b.y + dy, z = p.z }
        local k = q.x .. "," .. q.y
        if not visto[k] and d2(q, p) <= LONGE then
          visto[k] = true
          local tile = g_map.getTile(q)
          if tile and tile:isWalkable() and not tile:hasCreature() and not Pala.corEscada(q) then
            local n = vale(q, bichos) - d2(q, p) * 0.7
            if not nota or n > nota then melhor, nota = q, n end
          end
        end
      end end
    end
  end
  return melhor
end
local function largar() if indo then indo = nil if Pala.donoDoPasso() == "exeta" then Pala.pararPassos() end end end
function Pala.exetaIndo() return indo ~= nil end -- ritmo.lua e nave.lua: nao puxam o Knight enquanto ele vai salvar o mago
local function podeAndar()
  if #Pala.teclasDeAndar() > 0 then teclaEm = now end
  if not cfg.exetaIr or now - teclaEm < 900 or hppercent() <= cfg.hpCritico or now - parei < 2500 then return false end
  if Pala.voltando() or Pala.indo() or Pala.naveSaindo() or Pala.cacaAtiva() or Pala.salvarAnda() then return false end
  return not (Pala.questAtiva() and Pala.naveMC()) -- na quest so o Knight da frente sai do lugar; quem esta na fila fica na fila
end
macro(50, function()
  if not cfg.exeta or cfg.voc ~= "EK" or now < recusou or hppercent() <= 0 or isInPz() or Pala.emPvp or Pala.revidando() or Pala.pvpAtivo() or Pala.bossSala() then return largar() end
  local bichos, gente = olhar()
  if #bichos == 0 or #gente == 0 then return largar() end
  local perigo = pesar(bichos, gente)
  local p = pos()
  local aqui, soltos = vale(p, bichos)
  -- 1) a magia: colou, chama. Com bicho de mago do lado nem espera guardar mana
  if aqui > 0 and Pala.canCast("exeta res", soltos > 0 and 0 or Pala.reserva()) and (hppercent() > cfg.hpCritico or soltos > 0) then
    Pala.exetaEm = now
    Pala.cast("exeta res")
  end
  -- 2) andar: so se sobrou bicho em cima de mago fora do meu alcance
  if perigo <= soltos or not podeAndar() then return largar() end
  local q = lugar(bichos, p)
  if not q or vale(q, bichos) <= aqui then return largar() end
  if not indo then indo = { t = now } end
  if now - indo.t > 4000 then parei = now return largar() end -- nao consigo chegar: tento de novo daqui a pouco
  if CaveBot.isOn() then CaveBot.delay(300) end
  if g_game.getChaseMode() == 1 then g_game.setChaseMode(0) end -- o ataque puxaria de volta para o alvo
  if g_game.isFollowing() then g_game.cancelFollow() end
  if q.x == p.x and q.y == p.y then return end
  Pala.liso(q, { prec = 0, raio = 14, max = 8, dono = "exeta", tent = { { pisoLimpo = true, precision = 0 }, { precision = 0 } } })
end)
