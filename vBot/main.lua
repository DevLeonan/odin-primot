UI.Separator()

function autoBuffSpell(parent)
  local lastBuffSpell = 0
  macro(100, "Auto Buff spell", nil, function()
    if not hasPartyBuff() or now > lastBuffSpell + 90000 then
      if saySpell(storage.autoBuffText, 2000) then
        lastBuffSpell = now
      end
    end
  end, parent)

  addTextEdit("autoBuffText", storage.autoBuffText or "utito tempo san", function(widget, text)
    storage.autoBuffText = text
  end, parent)
end

autoBuffSpell(batTab)
