-- TRAVA DO CASTLE
-- Regra 15 do Primot: proibido usar scripts para dominar o Castle 24h.
-- Dentro de uma area marcada, TODOS os macros desta custom param (inclusive a cura).
Pala.usarAba("Util")
Pala.titulo("Castle 24h (regra 15)")
Pala.switch("castleTrava", "Pausar no castle")
local label = Pala.texto("")
local function mostrar() label:setText("Areas marcadas: " .. #cfg.castles) end
Pala.botao("Marcar castle aqui", function()
  local p = pos()
  table.insert(cfg.castles, { x = p.x, y = p.y })
  mostrar()
end)
Pala.botao("Apagar areas", function()
  cfg.castles = {}
  mostrar()
end)
mostrar()
Pala.switch("pausa", "Pausar tudo")

function Pala.noCastle()
  if not cfg.castleTrava then return false end
  local p = pos()
  for _, c in ipairs(cfg.castles) do
    if math.max(math.abs(p.x - c.x), math.abs(p.y - c.y)) <= 30 then return true end
  end
  return false
end
function Pala.pausado() return cfg.pausa or Pala.noCastle() end

local function travar()
  for _, m in ipairs(_macros) do
    if not m.palaTrava then
      m.palaTrava = true
      local original = m.callback
      m.callback = function(self)
        if Pala.pausado() then return true end
        return original(self)
      end
    end
  end
end
travar()
schedule(5000, travar) -- macros criados depois

local estava = false
local m = macro(200, function()
  local agora = Pala.pausado()
  if agora ~= estava then
    estava = agora
    Pala.aviso(agora and "Tudo PAUSADO, inclusive a cura." or "Scripts ativos de novo.")
  end
end)
m.palaTrava = true -- este continua rodando para avisar quando a pausa acaba

Pala.aviso("ODIN carregado. Bom up!")
