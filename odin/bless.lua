-- BLESS: ninguem meu sai do templo sem o SERVIDOR confirmar. Antes o bot pedia 2 vezes e, sem resposta (o servidor recusa comandos seguidos:
-- "Please wait a few seconds"), saia assim mesmo; e o lider nao sabia se os outros ja tinham bless.
-- tenho: confirmado nesta vida (so a morte apaga). fresco: confirmado nesta passagem pelo templo
local tenho, fresco, vez, espera, estava, desde, avisou, morto = false, false, -1e9, 0, false, nil, -1e9, false
function Pala.blessOk(urgente) -- urgente (alguem apanhando): basta ter confirmado nesta vida
  return cfg.afkSemBless == true or tenho and (fresco or urgente == true)
end
function Pala.blessEstado() return cfg.afkSemBless == true or tenho end -- vai no arquivo da nave: o lider espera por quem nao tem
function Pala.pedirBless(forcar) -- um pedido por vez, no ritmo que o servidor aceita
  if hppercent() <= 0 or not forcar and now - vez < math.max(espera, 2600) then return false end
  vez, espera = now, 0
  Pala.segurarVenda(4000)
  say("!bless")
  return true
end
onTextMessage(function(_, t)
  if hppercent() <= 0 then return end
  local r = Pala.lerBless(t)
  if r == "ok" and now - vez < 15000 or r == "ok" and now - (tonumber(Pala.disseBless) or -1e9) < 15000 then
    if not tenho then Pala.arquivo("bless.txt", "confirmado") end
    tenho, fresco, desde, cfg.blessViva = true, true, nil, true -- blessViva: so para o texto da morte
    Pala.semBless = nil
  elseif r == "sem" and now - vez < 4000 then espera = 20000 -- sem gold: quem pede dinheiro e a nave.lua e a stamina.lua
  elseif t:lower():find("wait a few seconds") and now - vez < 1500 then espera = 2200 vez = now - 400 end
end)
macro(200, function()
  if hppercent() <= 0 or modules.game_playerdeath.deathWindow then
    if not morto then morto = true Pala.arquivo("bless.txt", tenho and "morri COM bless" or cfg.blessViva and "morri, bless confirmada antes de o bot recarregar" or "MORRI SEM BLESS confirmada") cfg.blessViva = nil end
    tenho, fresco, desde = false, false, nil
    return
  end
  morto = false
  local aqui = Pala.noTemplo()
  if aqui and not estava then fresco = false end
  estava = aqui
  if not aqui then desde = nil return end
  if cfg.afkSemBless or tenho and fresco then return end
  if now - (tonumber(Pala.goldChegou) or -1e9) < 3000 then espera = 0 end
  desde = desde or now
  Pala.pedirBless()
  if now - desde > 30000 and now - avisou > 60000 then
    avisou = now
    Pala.arquivo("bless.txt", "30 s pedindo e o servidor nao confirmou: " .. (Pala.semBless and "sem gold" or "sem resposta"))
    Pala.aviso("Ainda SEM BLESS" .. (Pala.semBless and " (falta gold)" or "") .. ". Nao saio do templo sem ela.", "perigo")
  end
end)
