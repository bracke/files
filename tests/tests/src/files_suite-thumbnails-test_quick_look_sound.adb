with Files.Application.Film_Pictures;
with Files.Application.Window_Polls;
with Files.Commands.Status;
with Files.Controller.Testing;
with Files.Events;
with Files.File_System.Search;
with Files.Input_Actions;
with Files.Model.Playback;
with Files.Model.Quick_Look;
with Files.Quick_Look.Preparation;
with Files.Rendering.Layouts.Dialogs;
with Files.Rendering.Testing;
with Files.Sound_Types;
with Files_Suite.Listings;
with Files_Suite.Support.Models;
with Files_Suite.Support.Timing;
with Guikit.Input;
separate (Files_Suite.Thumbnails)
   --  A music file's preview plays it: a bar under it with a button, the
   --  position and the volume, the keys, and what the player says. The sound
   --  is silence; on a host with no sound output playing it fails, and says so.
   procedure Test_Quick_Look_Sound (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      package Playback renames Files.Model.Playback;
      package Dialogs renames Files.Rendering.Layouts.Dialogs;
      use type Files.Input_Actions.Input_Action_Kind;
      use type Files.Sound_Types.Song_Repeat;
      use type Files.Sound_Types.Sound_Slider;

      Key      : constant Files.Application.Window_Key := 133;
      Width    : constant Natural := 900;
      Height   : constant Natural := 700;
      LH       : constant Positive := 20;
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Source   : Files.Model.Window_Model;
      Own      : Files.Model.Window_Model;
      Film     : Files.Application.Film_Pictures.Film_View;
      Changed  : Boolean;

      --  Ten seconds of silence, 8000 samples of 8 bits a second.
      function Silence return String is
         function Four (Value : Natural) return String is
           [Character'Val (Value mod 256), Character'Val (Value / 256 mod 256),
            Character'Val (Value / 65_536 mod 256), Character'Val (Value / 16_777_216)];
         function Two (Value : Natural) return String is (Four (Value) (1 .. 2));
         Samples : constant := 80_000;
      begin
         return
           "RIFF" & Four (36 + Samples) & "WAVEfmt " & Four (16) & Two (1) & Two (1) & Four (8_000) & Four (8_000)
           & Two (1) & Two (8) & "data" & Four (Samples) & [1 .. Samples => Character'Val (128)];
      end Silence;

      procedure Poll is
      begin
         Files.Application.Window_Polls.Poll_Sound (Own, Key, Film, Changed);
      end Poll;

      procedure Preview (Name : String) is
         Load : constant Files.File_System.Directory_Load_Result :=
           Files_Suite.Listings.Load_Directory (Root, Settings);
      begin
         Files.Model.Initialize (Source, Root, Load.Items, Root);
         Files_Suite.Support.Models.Select_Name (Source, Name);
         Files.Model.Quick_Look.Open
           (Source, Files.Quick_Look.Preparation.Prepare (Files.Model.Selection.Selected_Item (Source)));
         Files.Controller.Open_Preview_Window (Source, Own, Settings);
         for Attempt in Files_Suite.Support.Timing.Polling loop
            Poll;
            exit when not Playback.Needs_Info (Own);
         end loop;
         Assert (not Playback.Needs_Info (Own), "the file is read for its sound");
      end Preview;

      procedure Press (Code : Guikit.Input.Key_Code; Shift : Boolean := False) is
         Result : constant Files.Controller.Controller_Result :=
           Files.Controller.Testing.Handle_Key
             (Own, Settings, Code, [Guikit.Input.Shift_Key => Shift, others => False]);
         pragma Unreferenced (Result);
      begin
         null;
      end Press;

      procedure Report (State : Files.Sound_Types.Sound_State; Position : Natural; Holding : Boolean := False) is
      begin
         Playback.Set_Report (Own, (Playback.Order (Own).Serial, State, Position), Holding);
      end Report;
   begin
      Reset_Root;
      Write_Binary_File (Join (Root, "silence.wav"), Silence);
      Write_Binary_File (Join (Root, "false.mp3"), "no sound at all");
      Write_File (Join (Root, "words.txt"), "words" & ASCII.LF);

      Preview ("silence.wav");
      Assert (Playback.Is_Shown (Own) and then Playback.Can_Play (Own) and then not Playback.Is_Playing (Own),
              "it can be played, and is not before it is asked for");
      Files_Suite.Support.Assert_Equal (Playback.Length (Own), 10_000, "how long it is");

      --  The bar: under the content, its parts in their order, and a click
      --  on each.
      declare
         Snap  : constant Files.Rendering.View_Snapshot := Files.Rendering.Testing.Build_Snapshot (Own);
         Frame : constant Files.Rendering.Frame_Commands :=
           Files.Rendering.Build_Frame_Commands (Snap, Width, Height, LH);
         Area  : constant Files.Rendering.Layout_Metrics :=
           Files.Rendering.Layouts.Calculate_Layout (Snap, Width, Height, LH);
         Panel : constant Dialogs.Quick_Look_Layout :=
           Dialogs.Calculate_Quick_Look_Layout
             (Area, LH, Whole => True, Sound => True, Switch => Files.Sound_Types.Play_On_Switch);
         Plain : constant Dialogs.Quick_Look_Layout :=
           Dialogs.Calculate_Quick_Look_Layout (Area, LH, Whole => True, Sound => False);
         Narrow : constant Dialogs.Sound_Bar_Layout :=
           Dialogs.Calculate_Quick_Look_Layout
             (Files.Rendering.Layouts.Calculate_Layout (Snap, 220, Height, LH), LH, Whole => True,
              Sound => True, Switch => Files.Sound_Types.Play_On_Switch).Sound_Bar;
         Bar   : Dialogs.Sound_Bar_Layout renames Panel.Sound_Bar;

         function Click (Box : Dialogs.Preview_Button_Box; Across : Natural) return Files.Input_Actions.Input_Action is
           (Files.Events.Translate_Click
              (Snapshot => Snap, Frame => Frame, X => Box.X + Across, Y => Box.Y + Box.Height / 2,
               Width => Width, Height => Height, Line_Height => LH));
      begin
         Assert (Bar.Box.Height > 0 and then Panel.Content_Y + Panel.Content_Height <= Bar.Box.Y
                 and then Bar.Box.Y + Bar.Box.Height = Panel.Y + Panel.Height, "the bar is under the content");
         Assert (Plain.Sound_Bar.Box.Height = 0 and then Plain.Content_Height > Panel.Content_Height,
                 "what is no music has none");
         Assert (Bar.Play.X + Bar.Play.Width <= Bar.Switch.X
                 and then Bar.Switch.X + Bar.Switch.Width <= Bar.Repeat.X
                 and then Bar.Repeat.X + Bar.Repeat.Width <= Bar.Shuffle.X
                 and then Bar.Shuffle.X + Bar.Shuffle.Width <= Bar.Elapsed.X
                 and then Bar.Elapsed.X + Bar.Elapsed.Width <= Bar.Position.X
                 and then Bar.Position.X + Bar.Position.Width <= Bar.Total.X
                 and then Bar.Total.X + Bar.Total.Width <= Bar.Volume_Icon.X
                 and then Bar.Volume_Icon.X + Bar.Volume_Icon.Width <= Bar.Volume.X
                 and then Bar.Volume.X + Bar.Volume.Width <= Width, "its parts follow each other");
         Assert (Narrow.Play.Width > 0 and then Narrow.Position.Width > 0 and then Narrow.Volume.Width = 0,
                 "a narrow bar keeps the button and the position");
         Assert ((for some Item of Frame.Overlay_Text => Item.Text = To_Unbounded_String ("0:10")),
                 "it says how long the sound is");
         Assert (Click (Bar.Play, 3).Kind = Files.Input_Actions.Command_Input_Action
                 and then Click (Bar.Play, 3).Command = Files.Commands.Toggle_Preview_Playback_Command,
                 "the button plays");
         Assert (Click (Bar.Switch, 3).Kind = Files.Input_Actions.Command_Input_Action
                 and then Click (Bar.Switch, 3).Command = Files.Commands.Toggle_Play_On_Command,
                 "the switch beside it says whether the next song follows");
         Assert (Click (Bar.Repeat, 3).Command = Files.Commands.Cycle_Song_Repeat_Command
                 and then Click (Bar.Shuffle, 3).Command = Files.Commands.Toggle_Shuffle_Command,
                 "the two after that repeat and shuffle");
         Assert (Click (Bar.Position, 9).Kind = Files.Input_Actions.Sound_Slider_Begin_Input_Action
                 and then Click (Bar.Position, 9).Slider = Files.Sound_Types.Position_Slider
                 and then Click (Bar.Volume, 9).Slider = Files.Sound_Types.Volume_Slider,
                 "a press takes hold of a slider");
         Files_Suite.Support.Assert_Equal
           (Dialogs.Slider_Value_At (Bar.Position.X, Bar.Position, LH, 10_000), 0, "its left end");
         Files_Suite.Support.Assert_Equal
           (Dialogs.Slider_Value_At (Bar.Position.X + Bar.Position.Width, Bar.Position, LH, 10_000), 10_000,
            "its right end");
         declare
            Track_X, Track_W, Knob_X : Natural;
         begin
            Dialogs.Slider_Track (Bar.Position, LH, 5_000, 10_000, Track_X, Track_W, Knob_X);
            Files_Suite.Support.Assert_Equal (Knob_X, Track_X + Track_W / 2, "half way is in the middle");
         end;
      end;

      --  The keys, and what the player says.
      Press (Guikit.Input.Key_Right, Shift => True);
      Files_Suite.Support.Assert_Equal (Playback.Position (Own), 5_000, "Shift+Right goes on five seconds");
      Press (Guikit.Input.Key_Left, Shift => True);
      Press (Guikit.Input.Key_Left, Shift => True);
      Files_Suite.Support.Assert_Equal (Playback.Position (Own), 0, "and back, no further than its beginning");
      Press (Guikit.Input.Key_Down, Shift => True);
      Files_Suite.Support.Assert_Equal (Playback.Volume (Own), 90, "Shift+Down plays it lower");
      Press (Guikit.Input.Key_P);
      Assert (Playback.Is_Playing (Own) and then Playback.Order (Own).Playing, "P plays");
      Report (Files.Sound_Types.Sounding, 1_500);
      Files_Suite.Support.Assert_Equal (Playback.Position (Own), 1_500, "the bar follows the player");
      Files.Controller.Set_Preview_Position (Own, 7_000, Settled => False);
      Report (Files.Sound_Types.Sounding, 1_600, Holding => True);
      Files_Suite.Support.Assert_Equal (Playback.Position (Own), 7_000, "but not while it is held");
      declare
         Before : constant Files.Sound_Types.Sound_Order := Playback.Order (Own);
      begin
         Files.Controller.Set_Preview_Position (Own, 7_000, Settled => True);
         Assert (Playback.Order (Own).Seeks /= Before.Seeks and then Playback.Order (Own).From = 7_000,
                 "let go, it is played from there");
         Playback.Set_Report (Own, (Before.Serial, Files.Sound_Types.Sounding, 1_700), Holding => False);
         Files_Suite.Support.Assert_Equal (Playback.Position (Own), 7_000, "an answer to an earlier order is dropped");
      end;
      Press (Guikit.Input.Key_P);
      Assert (not Playback.Is_Playing (Own), "P pauses");
      Files_Suite.Support.Assert_Equal (Playback.Position (Own), 7_000, "where it was");
      Press (Guikit.Input.Key_P);
      Report (Files.Sound_Types.Ended, 0);
      Assert (not Playback.Is_Playing (Own) and then Playback.Position (Own) = 0,
              "at its end it stops, to be played again");

      --  The player itself, from half way: it gets on, or says it cannot.
      Files.Controller.Set_Preview_Position (Own, 5_000, Settled => True);
      Press (Guikit.Input.Key_P);
      for Attempt in Files_Suite.Support.Timing.Polling loop
         Poll;
         exit when not Playback.Is_Playing (Own) or else Playback.Position (Own) > 5_200;
      end loop;
      Assert (Playback.Message_Key (Own) = "quick_look.sound.failed"
              or else (Playback.Is_Playing (Own) and then Playback.Position (Own) in 5_200 .. 9_000),
              "played from where it was, or said not to be" & Playback.Position (Own)'Image);

      --  Another file ends it, and begins anew with the same volume.
      Preview ("false.mp3");
      Assert (Playback.Is_Shown (Own) and then not Playback.Can_Play (Own) and then not Playback.Is_Playing (Own)
              and then Playback.Message_Key (Own) = "quick_look.sound.unsupported",
              "what is no sound says so");
      Assert (not Files.Commands.Status.Is_Enabled (Files.Commands.Toggle_Preview_Playback_Command, Own),
              "and cannot be played");
      Preview ("words.txt");
      Assert (not Playback.Is_Shown (Own), "a text has no sound");
      Poll;

      --  A song heard to its end is followed by the folder's next one, past
      --  what cannot be heard; the last one ends it, and so does the switch.
      Write_Binary_File (Join (Root, "a.wav"), Silence);
      Write_Binary_File (Join (Root, "b.mp3"), "no sound at all");
      Write_Binary_File (Join (Root, "c.wav"), Silence);
      Preview ("a.wav");
      Assert (Playback.Plays_On (Own), "the next song follows unless that is switched off");
      declare
         procedure Hear_Out is
         begin
            if not Playback.Is_Playing (Own) then
               Press (Guikit.Input.Key_P);
            end if;
            Report (Files.Sound_Types.Ended, 0);
            for Attempt in Files_Suite.Support.Timing.Polling loop
               Files.Controller.Advance_Songs (Own);
               exit when Playback.Is_Playing (Own);
               Poll;
               exit when not Playback.Needs_Info (Own) and then not Playback.Is_Playing (Own)
                 and then Playback.Message_Key (Own) = "";
            end loop;
         end Hear_Out;

         function Shown return String is (To_String (Files.Model.Selection.Selected_Item (Own).Name));
      begin
         Hear_Out;
         Files_Suite.Support.Assert_Equal (Shown, "c.wav", "the next one that can be heard is shown");
         Assert (Playback.Is_Playing (Own), "and played");
         Press (Guikit.Input.Key_S);
         Assert (not Playback.Plays_On (Own), "S switches it off");
         Hear_Out;
         Files_Suite.Support.Assert_Equal (Shown, "c.wav", "then none follows, though there is one");
         Assert (not Playback.Is_Playing (Own), "and it is silent");
         Press (Guikit.Input.Key_S);
         Preview ("silence.wav");
         Hear_Out;
         Files_Suite.Support.Assert_Equal (Shown, "silence.wav", "after the last none follows");

         --  Repeated: the song itself, then the folder from its first.
         Press (Guikit.Input.Key_R);
         Assert (Playback.Repeats (Own) = Files.Sound_Types.Repeat_Folder, "R repeats the folder");
         Hear_Out;
         Files_Suite.Support.Assert_Equal (Shown, "a.wav", "after the last comes the first");
         Press (Guikit.Input.Key_R);
         Assert (Playback.Repeats (Own) = Files.Sound_Types.Repeat_Song, "and then the song");
         Report (Files.Sound_Types.Ended, 0);
         Assert (Playback.Is_Playing (Own) and then Playback.Position (Own) = 0, "which begins again at its end");
         Files_Suite.Support.Assert_Equal (Shown, "a.wav", "no other is shown");
         Press (Guikit.Input.Key_R);
         Assert (Playback.Repeats (Own) = Files.Sound_Types.No_Repeat, "and then nothing");

         --  Shuffled: each that can be heard once, then none.
         Press (Guikit.Input.Key_H);
         Assert (Playback.Shuffles (Own), "H shuffles");
         declare
            Had : Files.Types.String_Sets.Set;
         begin
            for Song in 1 .. 3 loop
               Had.Include (Shown);
               Hear_Out;
            end loop;
            Files_Suite.Support.Assert_Equal (Natural (Had.Length), 3, "three songs, none of them twice");
            Assert (not Playback.Is_Playing (Own), "all heard, none follows");
         end;
         --  The last one tried may be the one that cannot be heard.
         Preview ("a.wav");
         Press (Guikit.Input.Key_R);
         Hear_Out;
         Assert (Playback.Is_Playing (Own), "repeated, another round begins");
         Press (Guikit.Input.Key_S);
         Assert (not Playback.Shuffles (Own) and then Playback.Repeats (Own) = Files.Sound_Types.No_Repeat,
                 "no next song: neither shuffled nor repeated");
      end;
   exception
      when others =>
         --  Silence what may be played still.
         Files.Model.Quick_Look.Close (Own);
         Poll;
         raise;
   end Test_Quick_Look_Sound;
