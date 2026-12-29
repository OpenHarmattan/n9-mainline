-- The earpiece is for calls. While one switches the built-in card from the speaker to the
-- earpiece, WirePlumber would move everything else there too, at the full level of a call and next
-- to the ear. Other streams now wait without an output, and return to the speaker after the call.

SimpleEventHook {
  name = "n9/earpiece-is-for-calls",
  after = { "linking/find-best-target", "linking/get-filter-from-target" },
  before = "linking/prepare-link",
  interests = {
    EventInterest {
      Constraint { "event.type", "=", "select-target" },
    },
  },
  execute = function (event)
    local target = event:get_data ("target")
    if not target or event:get_subject ().properties ["media.role"] == "Communication" then
      return
    end
    local node = target:get_associated_proxy ("node")
    if node and node.properties ["device.profile.name"] == "HiFi: Earpiece: sink" then
      event:set_data ("target", nil)
    end
  end
}:register ()
