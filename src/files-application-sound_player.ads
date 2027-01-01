with Files.Application.Film_Pictures;
with Files.Sound_Types;

--  A previewed music file or film, played off the UI thread: opening a
--  file, or the host's sound output, may take its time. One task plays for
--  all windows, one sound at a time, so playing in one silences another. A
--  file is open only while it is heard: one paused is opened again where it
--  was, and holds up no rename or removal meanwhile.
private package Files.Application.Sound_Player is

   --  Have a window's order carried out, and say what became of it. Called on
   --  every poll; an order is carried out once.
   --
   --  @param Owner The window's key.
   --  @param Order What it wants (Files.Model.Playback.Order); nothing is done
   --    for one without a Serial.
   --  @param Report What the player is doing with it.
   procedure Follow
     (Owner  : Window_Key;
      Order  : Files.Sound_Types.Sound_Order;
      Report : out Files.Sound_Types.Sound_Report);

   --  The picture shown now of the film a window plays, when View has an
   --  older one.
   --
   --  @param Owner The window's key.
   --  @param Order Its order, as handed to Follow.
   --  @param View What the window shows of the film, updated.
   --  @param Changed Whether it has another picture now.
   procedure Take_Picture
     (Owner   : Window_Key;
      Order   : Files.Sound_Types.Sound_Order;
      View    : in out Files.Application.Film_Pictures.Film_View;
      Changed : out Boolean);

   --  Silence a window's sound and forget its order: its preview, or the
   --  window, went. Costs nothing when it has none.
   --
   --  @param Owner The window's key.
   procedure Release (Owner : Window_Key);

end Files.Application.Sound_Player;
