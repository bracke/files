with Ada.Strings.Unbounded;

--  A previewed music file or film played: what is known of it, what the
--  window asks of the player, and what the player says back. Times are in
--  milliseconds.
package Files.Sound_Types is

   --  Louder there is not: the sound as it is in the file.
   Full_Volume : constant := 100;

   subtype Volume_Percent is Natural range 0 .. Full_Volume;

   --  The sliders of a preview's sound bar.
   type Sound_Slider is (No_Slider, Position_Slider, Volume_Slider);

   --  The switch beside a sound bar's play button.
   --  @enum No_Switch It has none.
   --  @enum Subtitles_Switch A film's subtitles.
   --  @enum Play_On_Switch Whether the folder's next song follows this one.
   type Sound_Switch is (No_Switch, Subtitles_Switch, Play_On_Switch);

   --  What is played again once it was heard.
   --  @enum No_Repeat Nothing.
   --  @enum Repeat_Folder The folder's songs, from the first after the last.
   --  @enum Repeat_Song The song itself.
   type Song_Repeat is (No_Repeat, Repeat_Folder, Repeat_Song);

   --  What reading a file's beginning says of its sound, or its pictures.
   --  @field Playable Whether its format can be played.
   --  @field Length How long it is; 0 when the file does not say.
   --  @field Subtitled Whether a film has subtitles, its own or beside it.
   type Sound_Info is record
      Playable : Boolean := False;
      Length   : Natural := 0;
      Subtitled : Boolean := False;
   end record;

   --  What a window wants heard, or seen. Each change of it has a number of its own,
   --  by which the player knows a new one and a report the one it answers.
   --  @field Path The file.
   --  @field Film It has pictures, which are to be shown with its sound.
   --  @field Serial The number of this order; 0 when nothing was ordered.
   --  @field Playing Whether it is to be heard.
   --  @field From Where it begins, or goes on at once Seeks has changed.
   --  @field Seeks Changes with each move to another place.
   --  @field Volume How loud, in percent.
   --  @field Subtitles A film's are to be drawn on its pictures.
   type Sound_Order is record
      Path    : Ada.Strings.Unbounded.Unbounded_String;
      Film    : Boolean := False;
      Serial  : Natural := 0;
      Playing : Boolean := False;
      From    : Natural := 0;
      Seeks   : Natural := 0;
      Volume  : Volume_Percent := Full_Volume;
      Subtitles : Boolean := False;
   end record;

   --  What the player is doing with an order.
   --  @enum Starting It was not carried out yet.
   --  @enum Sounding It is heard.
   --  @enum Silent It is not heard: paused, or another window's sound is.
   --  @enum Ended It was heard to its end.
   --  @enum Failed It could not be played.
   type Sound_State is (Starting, Sounding, Silent, Ended, Failed);

   --  @field Serial The order it answers.
   --  @field State What became of it.
   --  @field Position How far the listener has got, while Sounding.
   type Sound_Report is record
      Serial   : Natural := 0;
      State    : Sound_State := Silent;
      Position : Natural := 0;
   end record;

end Files.Sound_Types;
