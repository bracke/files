with Files.Sound_Types;
with Files.Types;

--  Playing a music file or a film in its preview: what the sound bar shows and what
--  the window's player is asked for. It is kept for the file previewed, as it
--  was listed; another file, or the same one written again, begins anew and
--  silent. Only the volume, and whether subtitles are shown, are kept from one
--  to the next.
package Files.Model.Playback is

   --  How far Shift with an arrow key moves, in milliseconds and percent.
   Seek_Step   : constant := 5_000;
   Volume_Step : constant := 10;

   --  Whether the preview shown has a sound bar: a music file's, or a film's.
   --
   --  @param Model Model to inspect.
   --  @return Whether it has.
   function Is_Shown (Model : Window_Model) return Boolean;

   --  Whether the file previewed is still to be read for its sound.
   --
   --  @param Model Model to inspect.
   --  @return True until Set_Info has said.
   function Needs_Info (Model : Window_Model) return Boolean;

   --  Take what reading the file said; dropped when another is shown.
   --
   --  @param Model Model to update.
   --  @param Path The file read.
   --  @param Info What it said.
   procedure Set_Info (Model : in out Window_Model; Path : String; Info : Files.Sound_Types.Sound_Info);

   --  Whether the sound shown can be played.
   --
   --  @param Model Model to inspect.
   --  @return True once the file was read and its format is known.
   function Can_Play (Model : Window_Model) return Boolean;

   --  Whether it is being played.
   --
   --  @param Model Model to inspect.
   --  @return True from the order to play on.
   function Is_Playing (Model : Window_Model) return Boolean;

   --  Why it is not heard, as a message's key.
   --
   --  @param Model Model to inspect.
   --  @return The key; "" when nothing is wrong.
   function Message_Key (Model : Window_Model) return String;

   --  @param Model Model to inspect.
   --  @return How far it has got.
   function Position (Model : Window_Model) return Natural;

   --  @param Model Model to inspect.
   --  @return How long it is; 0 while unknown.
   function Length (Model : Window_Model) return Natural;

   --  @param Model Model to inspect.
   --  @return How loud it is played.
   function Volume (Model : Window_Model) return Files.Sound_Types.Volume_Percent;

   --  Play, or pause; nothing unless Can_Play.
   --
   --  @param Model Model to update.
   procedure Toggle (Model : in out Window_Model);

   --  Go to another place, kept within the sound; nothing while its length
   --  is unknown.
   --
   --  @param Model Model to update.
   --  @param Position The place.
   --  @param Settled False while the slider is held: shown, and not yet
   --    played from there.
   procedure Move_To (Model : in out Window_Model; Position : Natural; Settled : Boolean := True);

   --  Move on or back from where it is.
   --
   --  @param Model Model to update.
   --  @param By Milliseconds, back when negative.
   procedure Move_By (Model : in out Window_Model; By : Integer);

   --  Set how loud it is played.
   --
   --  @param Model Model to update.
   --  @param Volume In percent.
   procedure Set_Volume (Model : in out Window_Model; Volume : Files.Sound_Types.Volume_Percent);

   --  Whether the film shown has subtitles.
   --
   --  @param Model Model to inspect.
   --  @return True once it was read and has some.
   function Has_Subtitles (Model : Window_Model) return Boolean;

   --  @param Model Model to inspect.
   --  @return Whether they are drawn on its pictures as it is played.
   function Shows_Subtitles (Model : Window_Model) return Boolean;

   --  Show its subtitles, or show them no more; nothing unless it has some.
   --
   --  @param Model Model to update.
   procedure Toggle_Subtitles (Model : in out Window_Model);

   --  Whether the sound shown is a song that another may follow.
   --
   --  @param Model Model to inspect.
   --  @return True for a music file that can be played.
   function Has_Play_On (Model : Window_Model) return Boolean;

   --  @param Model Model to inspect.
   --  @return Whether the folder's next song is played once this one has ended.
   function Plays_On (Model : Window_Model) return Boolean;

   --  Have the next song follow, or not; kept from one file to the next.
   --  Without it the folder is neither repeated nor shuffled.
   --  Nothing unless it has one that may.
   --
   --  @param Model Model to update.
   procedure Toggle_Play_On (Model : in out Window_Model);

   --  @param Model Model to inspect.
   --  @return What is played again once the song shown has ended.
   function Repeats (Model : Window_Model) return Files.Sound_Types.Song_Repeat;

   --  Go on to the next way of repeating: nothing, the folder's songs, the
   --  song. Repeating the folder has the next song follow. Kept from one
   --  file to the next; nothing unless another may follow.
   --
   --  @param Model Model to update.
   procedure Cycle_Repeat (Model : in out Window_Model);

   --  @param Model Model to inspect.
   --  @return Whether the next song is any one of the folder's not yet heard.
   function Shuffles (Model : Window_Model) return Boolean;

   --  Play the folder's songs in any order, each once, or in theirs again.
   --  Shuffling has the next song follow. Kept from one file to the next;
   --  nothing unless another may follow.
   --
   --  @param Model Model to update.
   procedure Toggle_Shuffle (Model : in out Window_Model);

   --  @param Model Model to inspect.
   --  @return The full paths of the songs the shuffled round has had.
   function Heard (Model : Window_Model) return Files.Types.String_Sets.Set;

   --  Begin another shuffled round, which has had none but the song shown.
   --
   --  @param Model Model to update.
   procedure Begin_Round (Model : in out Window_Model);

   --  Whether the song shown has ended and the next one is to follow: said
   --  once, and the song counted as heard.
   --
   --  @param Model Model to update.
   --  @param Due Whether it is.
   procedure Take_Next_Due (Model : in out Window_Model; Due : out Boolean);

   --  Play the sound shown as soon as the file was read for it.
   --
   --  @param Model Model to update.
   procedure Begin_Once_Known (Model : in out Window_Model);

   --  Whether the preview shown is a film's.
   --
   --  @param Model Model to inspect.
   --  @return Whether it has pictures to play.
   function Is_Film (Model : Window_Model) return Boolean;

   --  How large the film's picture is that the window shows; 0 by 0 before
   --  there is one.
   --
   --  @param Model Model to inspect.
   --  @return Its width.
   function Film_Width (Model : Window_Model) return Natural;

   --  @param Model Model to inspect.
   --  @return Its height.
   function Film_Height (Model : Window_Model) return Natural;

   --  Note that the window has a picture of the film to show. The picture
   --  itself stays the window's: it changes many times a second.
   --
   --  @param Model Model to update.
   --  @param Width The picture's width.
   --  @param Height Its height.
   procedure Set_Film_Size (Model : in out Window_Model; Width, Height : Natural);

   --  What the window's player is to do.
   --
   --  @param Model Model to inspect.
   --  @return The order; its Serial 0 when nothing was asked of this file.
   function Order (Model : Window_Model) return Files.Sound_Types.Sound_Order;

   --  Take what became of the order; an answer to an earlier one is dropped.
   --
   --  @param Model Model to update.
   --  @param Report What the player says.
   --  @param Holding The position's slider is held: where the player has
   --    got to does not move it.
   procedure Set_Report
     (Model   : in out Window_Model;
      Report  : Files.Sound_Types.Sound_Report;
      Holding : Boolean);

end Files.Model.Playback;
