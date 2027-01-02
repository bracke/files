with Files.Application.Film_Pictures;
with Files.Application.Window_Polls;
with Files.Controller.Testing;
with Files.File_System.Search;
with Files.Model.Playback;
with Files.Model.Quick_Look;
with Files.Quick_Look.Preparation;
with Files.Sound_Types;
with Files.Rendering.Layouts.Dialogs;
with Files.Rendering.Testing;
with Files_Suite.Listings;
with Files_Suite.Support.Models;
with Files_Suite.Support.Timing;
with Guikit.Input;
with Guikit.Shared_Bytes;
separate (Files_Suite.Thumbnails)
   --  A film's preview plays its pictures: one of it before it is asked for,
   --  the one at the place it is moved to, and those that follow as it is
   --  played. The film is silent and not compressed, twenty grey pictures
   --  for two seconds, each lighter than the one before.
   procedure Test_Quick_Look_Film (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      package Playback renames Files.Model.Playback;
      package Dialogs renames Files.Rendering.Layouts.Dialogs;

      Key      : constant Files.Application.Window_Key := 134;
      Width    : constant Natural := 900;
      Height   : constant Natural := 700;
      LH       : constant Positive := 20;
      Settings : constant Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Source   : Files.Model.Window_Model;
      Own      : Files.Model.Window_Model;
      Film     : Files.Application.Film_Pictures.Film_View;
      Changed  : Boolean := False;

      --  An AVI file of them, in YUV 4:2:0, ten a second.
      function Pictures return String is
         Count  : constant := 20;
         Pixels : constant := 64 * 32;

         function Four (Value : Natural) return String is
           [Character'Val (Value mod 256), Character'Val (Value / 256 mod 256),
            Character'Val (Value / 65_536 mod 256), Character'Val (Value / 16_777_216)];
         function Two (Value : Natural) return String is (Four (Value) (1 .. 2));
         function Chunk (Name, Content : String) return String is (Name & Four (Content'Length) & Content);

         Frames : Unbounded_String;
         Index  : Unbounded_String;
      begin
         for Number in 0 .. Count - 1 loop
            --  Where it is, counted from the list's name.
            Append (Index, "00db" & Four (16) & Four (4 + Length (Frames)) & Four (Pixels * 3 / 2));
            Append
              (Frames,
               Chunk ("00db",
                      [1 .. Pixels => Character'Val (20 + 10 * Number)] & [1 .. Pixels / 2 => Character'Val (128)]));
         end loop;
         return
           Chunk
             ("RIFF",
              "AVI "
              & Chunk
                  ("LIST",
                   "hdrl"
                   & Chunk ("avih",
                            Four (100_000) & Four (0) & Four (0) & Four (16) & Four (Count) & Four (0) & Four (1)
                            & Four (Pixels * 3 / 2) & Four (64) & Four (32) & [1 .. 16 => ASCII.NUL])
                   & Chunk
                       ("LIST",
                        "strl"
                        & Chunk ("strh",
                                 "vidsI420" & Four (0) & Four (0) & Four (0) & Four (1) & Four (10) & Four (0)
                                 & Four (Count) & Four (Pixels * 3 / 2) & Four (0) & Four (0) & Two (0) & Two (0)
                                 & Two (64) & Two (32))
                        & Chunk ("strf",
                                 Four (40) & Four (64) & Four (32) & Two (1) & Two (12) & "I420"
                                 & Four (Pixels * 3 / 2) & [1 .. 16 => ASCII.NUL])))
              & Chunk ("LIST", "movi" & To_String (Frames))
              & Chunk ("idx1", To_String (Index)));
      end Pictures;

      procedure Poll (Holding : Boolean := False) is
      begin
         Files.Application.Window_Polls.Poll_Sound (Own, Key, Film, Changed, Holding);
      end Poll;

      --  Which of the pictures is shown, by its grey: 0 the first.
      function Shown return Integer is
        (if Film.Shown.Width = 0 then -1
         else Integer
           ((Float (Guikit.Shared_Bytes.Element (Film.Shown.Pixels, 1)) * 219.0 / 255.0 + 16.0 - 20.0) / 10.0));

      procedure Await (Index : Natural; What : String; Holding : Boolean := False) is
      begin
         for Attempt in Files_Suite.Support.Timing.Polling loop
            Poll (Holding);
            exit when Shown = Index;
         end loop;
         Files_Suite.Support.Assert_Equal (Shown, Index, What);
      end Await;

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
         Assert (not Playback.Needs_Info (Own), "the file is read for what it plays");
      end Preview;

      procedure Press_P is
         Result : constant Files.Controller.Controller_Result :=
           Files.Controller.Testing.Handle_Key (Own, Settings, Guikit.Input.Key_P, [others => False]);
         pragma Unreferenced (Result);
      begin
         null;
      end Press_P;
   begin
      Reset_Root;
      Write_Binary_File (Join (Root, "greys.avi"), Pictures);
      Write_Binary_File (Join (Root, "false.mp4"), "no film at all");

      Preview ("greys.avi");
      Assert (Playback.Is_Film (Own) and then Playback.Can_Play (Own) and then not Playback.Is_Playing (Own),
              "it can be played, and is not before it is asked for");
      Files_Suite.Support.Assert_Equal (Playback.Length (Own), 2_000, "how long it is");
      Await (2, "its picture is the one a tenth of the way in, as its thumbnail's");

      --  As large as it fits, in the middle, with the view left out beneath.
      declare
         Snap  : constant Files.Rendering.View_Snapshot := Files.Rendering.Testing.Build_Snapshot (Own);
         Frame : constant Files.Rendering.Frame_Commands :=
           Files.Rendering.Build_Frame_Commands (Snap, Width, Height, LH);
         Panel : constant Dialogs.Quick_Look_Layout :=
           Dialogs.Calculate_Quick_Look_Layout
             (Files.Rendering.Layouts.Calculate_Layout (Snap, Width, Height, LH), LH, Whole => True, Sound => True);
      begin
         Files_Suite.Support.Assert_Equal (Frame.Film.Width, Panel.Content_Width, "as wide as the content");
         Files_Suite.Support.Assert_Equal (Frame.Film.Height, Panel.Content_Width / 2, "its shape is kept");
         Assert (Frame.Film.Y > Panel.Content_Y
                 and then Frame.Film.Y + Frame.Film.Height < Panel.Content_Y + Panel.Content_Height,
                 "and it stands in the middle");
         Assert ((for all Item of Frame.Overlay_Rectangles =>
                    Item.Y >= Panel.Content_Y + Panel.Content_Height or else Item.Y + Item.Height <= Panel.Content_Y),
                 "nothing is drawn over it");
         Assert ((for all Item of Frame.Icons => Item.Overlay or else Item.Y < Panel.Content_Y),
                 "nor is the view beneath it");
      end;

      --  Moved: a picture while the slider is held, the exact one after.
      Files.Controller.Set_Preview_Position (Own, 1_000, Settled => False);
      Await (10, "held, the picture follows the slider", Holding => True);
      Files.Controller.Set_Preview_Position (Own, 1_500, Settled => True);
      Await (15, "let go, it is the one at the place");
      Poll;
      Assert (not Changed, "which is read once");

      --  Played from there, with the pictures that follow, to its end.
      Files.Controller.Set_Preview_Position (Own, 500, Settled => True);
      Await (5, "moved back");
      Press_P;
      Assert (Playback.Is_Playing (Own), "P plays");
      declare
         Seen : Natural := 0;
         Last : Integer := 5;
      begin
         for Attempt in Files_Suite.Support.Timing.Polling loop
            Poll;
            if Changed then
               Assert (Shown >= Last, "its pictures follow each other, from where it was" & Shown'Image);
               Seen := Seen + (if Shown > Last then 1 else 0);
               Last := Shown;
            end if;
            exit when not Playback.Is_Playing (Own);
         end loop;
         Assert (Playback.Message_Key (Own) = "", "it is played without a failure " & Playback.Message_Key (Own));
         Assert (not Playback.Is_Playing (Own) and then Playback.Position (Own) = 0, "it stops at its end");
         --  A slow host leaves some out.
         Assert (Seen >= 3, "several of its pictures were shown" & Seen'Image);
      end;

      --  One with a subtitle file beside it has a button for it, and S.
      Write_Binary_File
        (Join (Root, "greys.srt"), "1" & ASCII.LF & "00:00:00,000 --> 00:00:02,000" & ASCII.LF & "Hello" & ASCII.LF);
      Preview ("false.mp4");
      Preview ("greys.avi");
      Assert (Playback.Has_Subtitles (Own) and then not Playback.Shows_Subtitles (Own), "they are off at first");
      declare
         Snap  : constant Files.Rendering.View_Snapshot := Files.Rendering.Testing.Build_Snapshot (Own);
         Area  : constant Files.Rendering.Layout_Metrics :=
           Files.Rendering.Layouts.Calculate_Layout (Snap, Width, Height, LH);
         Bar   : constant Dialogs.Sound_Bar_Layout :=
           Dialogs.Calculate_Quick_Look_Layout
             (Area, LH, Whole => True, Sound => True,
             Switch => Snap.Quick_Look.Sound.Switch not in Files.Sound_Types.No_Switch).Sound_Bar;
      begin
         Assert (Bar.Switch.Width > 0 and then Bar.Switch.X = Bar.Play.X + Bar.Play.Width
                 and then Bar.Elapsed.X > Bar.Switch.X + Bar.Switch.Width,
                 "its button stands beside the play button");
      end;
      declare
         Result : constant Files.Controller.Controller_Result :=
           Files.Controller.Testing.Handle_Key (Own, Settings, Guikit.Input.Key_S, [others => False]);
         pragma Unreferenced (Result);
      begin
         Assert (Playback.Shows_Subtitles (Own), "S shows them");
      end;
      Press_P;
      for Attempt in Files_Suite.Support.Timing.Polling loop
         Poll;
         exit when not Playback.Is_Playing (Own);
      end loop;
      Assert (Playback.Message_Key (Own) = "" and then not Playback.Is_Playing (Own), "and it plays with them");

      --  Another file ends it; what is no film says so.
      Preview ("false.mp4");
      Assert (not Playback.Can_Play (Own) and then Playback.Message_Key (Own) = "quick_look.film.unsupported"
              and then Film.Shown.Width = 0 and then Playback.Film_Width (Own) = 0,
              "what is no film says so, and shows nothing of the last");
      Files.Model.Quick_Look.Close (Own);
      Poll;
   exception
      when others =>
         Files.Model.Quick_Look.Close (Own);
         Poll;
         raise;
   end Test_Quick_Look_Film;
