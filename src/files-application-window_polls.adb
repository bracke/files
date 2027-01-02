with Files.Timing;
with Files.Application.Server_Connector;
with Files.Model.Command_Palette;
with Files.Model.Filtering;
with Files.Application.Handover_Runner;
with Files.Model.Handover;
with Files.Model.Network;
with Hostkit.Network_Places;
with Files.Application.Archive_Reader;
with Files.Application.Folder_Reader;
with Files.Folder_Differences;
with Files.Application.Media_Reader;
with Files.Media_Facts;
with Files.Model.Media_Details;
with Files.Application.Checksum_Reader;
with Files.File_System.Checksums;
with Files.Application.Extra_Info_Reader;
with Files.Application.Document_Reader;
with Files.Application.Copy_Measurer;
with Files.Application.Line_Counter;
with Files.Application.Preview_Decoder;
with Files.Application.Print_Runner;
with Files.Application.Sound_Player;
with Files.Application.Sound_Reader;
with Files.Sound_Types;
with Files.Model.Pasting;
with Files.Model.Playback;
with Files.Model.Printing;
with Files.Print_Types;
with Files.Documents;
with Files.Application.Text_Reader;
with Files.Application.Trash_Ageing;
with Files.Application.Tree_Reader;
with Files.Settings.Path_References;
with Files.Model.Info_Pane;
with Files.Model.Tree_Panel;
with Files.Operations.Archives.Listing;
with Files.Operations.Tree;
with Files.Model.Jobs;
with Files.File_System_Types;
with Ada.Calendar;
with Hostkit.Metadata;
with Files.File_System.Permissions;
with Files.File_System.Trash;
with Files.Model.Status_Samples;
with Files.UI_Types;
with Ada.Strings.Unbounded;
with Guikit.Shared_Bytes;
with Files.Extra_Info;
with Files.File_System;
with Files.Folder_Size;
with Files.Folder_Size.Measuring;
with Files.Images;
with Files.Items;
with Files.Model.Listing_Totals;
with Files.Model.Folder_Sizes;
with Files.Model.Thumbnails;
with Files.Model.Recent;
with Files.File_System.Readable_Text;
with Files.File_System.Thumbnails;
with Files.Model.Quick_Look;
with Files.Model.Selection;
with Files.Jobs.Process;
with Files.Quick_Look;
with Files.Types;
with Files.File_Types;

package body Files.Application.Window_Polls is

   --  The model, which knows no decoder, asks for sides by the same names.
   pragma Compile_Time_Error
     (Files.Quick_Look.Largest_Side /= Files.Images.Max_Decoded_Side
      or else Files.Quick_Look.Own_Side /= Files.Images.Own_Size,
      "a preview's largest side must be the largest a decode is made to");
   use Ada.Strings.Unbounded;
   use type Files.Types.Item_Kind;

   --  A size result changes the render revision, and a listing read in
   --  flight (or a paste) must see the revision it was started at. While one
   --  runs, measurements carry on but their results wait in the scan.
   function Folder_Sizes_Paused (Model : Files.Model.Window_Model) return Boolean is
     (Files.Model.Jobs.Foreground_Job_Is_Active (Model)
      or else (Files.Jobs.Process.Active (Files.Model.Jobs.Background_Refresh (Model))
               --  A search may go on for minutes, and folders are measured
               --  beside it.
               and then not Files.Model.Filtering.Search_Results_Are_Active (Model)));

   --  The info pane's checksum asked for (Info_Pane.Request_Checksum):
   --  read by Files.Application.Checksum_Reader's worker, recorded once read.
   procedure Poll_Checksum
     (Model : in out Files.Model.Window_Model;
      Owner : Files.Application.Window_Key)
   is
      Path : constant String := Files.Model.Info_Pane.Checksum_Wanted (Model);
   begin
      if Path /= "" then
         declare
            Item  : constant Files.Items.Directory_Item := Files.Model.Info_Pane.Checksum_Item (Model);
            Value : Files.File_System.Checksums.Checksum;
            Ready : Boolean;
            Asked : Boolean;
            --  The kind asked for, or SHA-256.
            Expected   : constant String := Files.Model.Info_Pane.Checksum_Expected (Model);
            Hex_Length : constant Positive := (if Expected = "" then 64 else Expected'Length);
         begin
            Files.Application.Checksum_Reader.Take (Owner, Item, Hex_Length, Value, Ready, Asked);
            if not Asked then
               Files.Application.Checksum_Reader.Request (Owner, Item, Hex_Length);
            elsif Ready then
               Files.Model.Info_Pane.Set_Checksum
                 (Model, Path, Value.Read, Ada.Strings.Unbounded.To_String (Value.Hex));
            end if;
         end;
      end if;
   end Poll_Checksum;

   procedure Poll_Connection
     (Model : in out Files.Model.Window_Model;
      Owner : Files.Application.Window_Key)
   is
      Address : constant String := Files.Model.Network.Connection_Wanted (Model);
   begin
      if Address /= "" then
         declare
            use type Hostkit.Network_Places.Connect_Status;
            Value : Files.Application.Server_Connector.Connection;
            Ready : Boolean;
            Asked : Boolean;
         begin
            Files.Application.Server_Connector.Take (Owner, Address, Value, Ready, Asked);
            if not Asked then
               Files.Application.Server_Connector.Request (Owner, Address);
            elsif Ready then
               Files.Model.Network.Set_Connection
                 (Model, Address, Value.Status = Hostkit.Network_Places.Connected,
                  Ada.Strings.Unbounded.To_String (Value.Folder), Ada.Strings.Unbounded.To_String (Value.Detail));
            end if;
         end;
      end if;
   end Poll_Connection;

   procedure Poll_Handover
     (Model : in out Files.Model.Window_Model;
      Owner : Files.Application.Window_Key)
   is
      Ready, Done : Boolean;
   begin
      if Files.Model.Handover.Is_Wanted (Model) then
         Files.Application.Handover_Runner.Poll
           (Owner, Files.Model.Handover.Serial (Model), Files.Model.Handover.Wanted (Model),
            Files.Model.Handover.Wanted_Paths (Model), Ready, Done);
         if Ready then
            Files.Model.Handover.Set_Outcome (Model, Done);
         end if;
      end if;
   end Poll_Handover;

   procedure Poll_Old_Trash
     (Model        : in out Files.Model.Window_Model;
      Owner        : Files.Application.Window_Key;
      Days         : Files.Settings.Trash_Age;
      Checked      : in out Ada.Real_Time.Time;
      Checked_Days : in out Files.Settings.Trash_Age)
   is
      Now   : constant Ada.Real_Time.Time := Ada.Real_Time.Clock;
      Ready : Boolean;
      Gone  : Files.Types.String_Vectors.Vector;
   begin
      if Days = 0 then
         Checked_Days := 0;
      elsif Days /= Checked_Days or else Files.Timing.Elapsed (Now, Checked, Ada.Real_Time.Seconds (3_600)) then
         Files.Application.Trash_Ageing.Poll (Owner, Days, Ready, Gone);
         if Ready then
            Checked := Now;
            Checked_Days := Days;
            for Path of Gone loop
               Files.Model.Recent.Note_Path_Removed (Model, Ada.Strings.Unbounded.To_String (Path));
            end loop;
         end if;
      end if;
   end Poll_Old_Trash;

   procedure Poll_Archive_Names
     (Model : in out Files.Model.Window_Model;
      Owner : Files.Application.Window_Key)
   is
      Archive : constant String := Files.Model.Command_Palette.Names_Wanted_Of (Model);
   begin
      if Archive /= "" then
         declare
            Found : Files.Operations.Archives.Listing.Entry_Names;
            Ready : Boolean;
         begin
            Files.Application.Archive_Reader.Poll
              (Owner, Archive, not Files.Model.Command_Palette.Song_Of (Model).Is_Empty, Found, Ready);
            if Ready then
               Files.Model.Command_Palette.Set_Archive_Names (Model, Found.Names, Readable => Found.Read);
            end if;
         end;
      end if;
   end Poll_Archive_Names;

   procedure Poll_Folder_Comparison
     (Model : in out Files.Model.Window_Model;
      Owner : Files.Application.Window_Key) is
   begin
      if Files.Model.Command_Palette.Wants_Comparison (Model) then
         declare
            Found : Files.Folder_Differences.Comparison;
            Ready : Boolean;
         begin
            Files.Application.Folder_Reader.Poll
              (Owner, Files.Model.Command_Palette.Left_Folder (Model),
               Files.Model.Command_Palette.Right_Folder (Model), Found, Ready);
            if Ready then
               Files.Model.Command_Palette.Set_Comparison (Model, Found);
            end if;
         end;
      end if;
   end Poll_Folder_Comparison;

   procedure Poll_Copy_Size
     (Model : in out Files.Model.Window_Model;
      Owner : Files.Application.Window_Key) is
   begin
      if Files.Model.Pasting.Wants_Bytes_Total (Model) then
         declare
            Sources : constant Files.Types.String_Vectors.Vector := Files.Model.Pasting.Sources (Model);
            Bytes   : Long_Long_Integer := 0;
            Ready   : Boolean := Sources.Is_Empty;
         begin
            if not Ready then
               Files.Application.Copy_Measurer.Poll (Owner, Sources, Bytes, Ready);
            end if;
            if Ready then
               Files.Model.Pasting.Set_Bytes_Total (Model, Bytes);
            end if;
         end;
      end if;
   end Poll_Copy_Size;

   procedure Poll_Selected_Item_Extra
     (Model       : in out Files.Model.Window_Model;
      Owner       : Files.Application.Window_Key;
      Show_Hidden : Boolean := True) is
   begin
      if Files.Model.Info_Pane.Selected_Item_Needs_Extra (Model) then
         declare
            Item  : constant Files.Items.Directory_Item := Files.Model.Selection.Selected_Item (Model);
            Extra : Files.Extra_Info.Info;
            Ready : Boolean;
            Asked : Boolean;
         begin
            --  Taken only when read for the item as listed now: a read of
            --  the file before a refresh relisted it is asked for again.
            Files.Application.Extra_Info_Reader.Take (Owner, Item, Show_Hidden, Extra, Ready, Asked);
            if not Asked then
               Files.Application.Extra_Info_Reader.Request (Owner, Item, Show_Hidden);
            elsif Ready then
               Files.Model.Info_Pane.Set_Selected_Item_Extra (Model, Extra);
            end if;
         end;
      end if;
      Poll_Checksum (Model, Owner);
   end Poll_Selected_Item_Extra;

   procedure Poll_Tree_Children
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model;
      Owner    : Files.Application.Window_Key)
   is
      Node : constant Natural := Files.Model.Tree_Panel.Pending_Load (Model);
   begin
      if Node = 0 then
         return;
      end if;
      declare
         Path    : constant String := Files.Model.Tree_Panel.Node_Path (Model, Node);
         Options : constant Files.Types.Listing_Options := Files.Settings.Listing_Options_Of (Settings);
         --  Folders are classified only for a sort by type: otherwise the
         --  maps are not copied on every poll while a read is in flight.
         Classes : constant Files.File_Types.Classification :=
           (if Files.Types."=" (Options.Sort_Field, Files.Types.Sort_Type)
            then Files.Settings.Classification_Of (Settings)
            else (others => <>));
         Load    : Files.File_System.Directory_Load_Result;
         Ready   : Boolean;
         Asked   : Boolean;
      begin
         --  Taken only when read with the settings in force now: a read
         --  made before the hidden filter changed is asked for again.
         Files.Application.Tree_Reader.Take (Owner, Path, Classes, Options, Load, Ready, Asked);
         if not Asked then
            Files.Application.Tree_Reader.Request (Owner, Path, Classes, Options);
         elsif Ready then
            Files.Operations.Tree.Apply_Tree_Children (Model, Node, Load);
         end if;
      end;
   end Poll_Tree_Children;

   procedure Poll_Folder_Sizes (Model : in out Files.Model.Window_Model) is
      Paused : constant Boolean := Folder_Sizes_Paused (Model);
      Taken  : Files.Folder_Size.Measurement_Vectors.Vector;
      --  The folder being measured and its totals so far, when new.
      Counting : Ada.Strings.Unbounded.Unbounded_String;
      So_Far   : Files.File_System_Types.Directory_Size_Result;
      Fresh    : Boolean := False;

      procedure Poll (Scan : in out Files.Folder_Size.Session) is
      begin
         Files.Folder_Size.Measuring.Step (Scan);
         --  Handed over a few times a second, not one by one: each hand-over
         --  gives the window a snapshot to patch.
         if not Paused then
            Files.Folder_Size.Measuring.Take_Due (Scan, Ada.Real_Time.Clock, Taken);
            Files.Folder_Size.Measuring.Take_Progress (Scan, Counting, So_Far, Fresh);
         end if;
      end Poll;
   begin
      Files.Model.Folder_Sizes.Update_Scan (Model, Poll'Access);
      declare
         Stale : Files.Folder_Size.Measurement_Vectors.Vector;

         procedure Measure_Again (Scan : in out Files.Folder_Size.Session) is
         begin
            for Folder of Stale loop
               Files.Folder_Size.Measuring.Measure_Again (Scan, To_String (Folder.Path), Folder.Listed);
            end loop;
         end Measure_Again;
      begin
         Files.Model.Folder_Sizes.Note (Model, Taken, Stale);
         if not Stale.Is_Empty then
            Files.Model.Folder_Sizes.Update_Scan (Model, Measure_Again'Access);
         end if;
      end;
      --  After the measurements: the totals so far are of a folder not done.
      if Fresh then
         Files.Model.Folder_Sizes.Note_Progress (Model, Counting, So_Far.Total_Bytes);
      end if;
   end Poll_Folder_Sizes;

   --  A paged document's page as it is to be shown, and its text as far as a
   --  search wants it.
   procedure Poll_Document
     (Model   : in out Files.Model.Window_Model;
      Owner   : Files.Application.Window_Key;
      Zooming : Boolean)
   is
      Path   : constant String := To_String (Files.Model.Quick_Look.Content_Of (Model).Image_Path);
      Stamp  : constant String := To_String (Files.Model.Quick_Look.Content_Of (Model).Source_Stamp);
      Shown  : constant Files.Model.Quick_Look.Page_Wanted := Files.Model.Quick_Look.Wanted_Page (Model);
      Wanted : constant Files.Model.Quick_Look.Page_Wanted :=
        (if Shown.Page > 0 then Shown else Files.Model.Quick_Look.Wanted_Ahead (Model));
      From   : constant Natural := Files.Model.Quick_Look.Wanted_Text (Model);
      Drawn  : Files.Documents.Page_Image;
      Text   : Files.Documents.Text_Read;
      Ready  : Boolean;
   begin
      if From > 0 then
         Files.Application.Document_Reader.Poll_Text (Owner, Path, Stamp, From, Text, Ready);
         if Ready then
            Files.Model.Quick_Look.Add_Text (Model, Path, From, Text.Pages);
         end if;
      end if;
      if Wanted.Page > 0 and then not Zooming then
         Files.Application.Document_Reader.Poll_Page
           (Owner, Path, Stamp, Wanted.Page, Wanted.Width, Wanted.Height, Wanted.Part, Drawn, Ready);
         if Ready then
            Files.Model.Quick_Look.Set_Page
              (Model, Path, Wanted, Drawn.Page_Count, Guikit.Shared_Bytes.To_Shared (Drawn.Image.Pixels),
               Drawn.Image.Width, Drawn.Image.Height);
         end if;
      end if;
   end Poll_Document;

   --  A PDF selected in a window with files gets ready for its preview.
   procedure Poll_Selected_Document (Model : Files.Model.Window_Model; Owner : Files.Application.Window_Key) is
   begin
      if not Files.Model.Quick_Look.Is_Window (Model)
        and then Files.Model.Selection.Selected_Count (Model) = 1
        and then not Files.Model.Selection.Includes_Temporary (Model)
      then
         declare
            Item : constant Files.Items.Directory_Item := Files.Model.Selection.Selected_Item (Model);
         begin
            if Files.File_System.Thumbnails.Is_Pdf_Item (Item.Kind, To_String (Item.Filetype), To_String (Item.Name))
            then
               Files.Application.Document_Reader.Get_Ready
                 (Owner, To_String (Item.Full_Path), To_String (Files.Quick_Look.Source_Stamp_Of (Item)),
                  Page => (if Item.Found.On_Page then Positive'Max (1, Item.Found.Number) else 1));
               return;
            end if;
         end;
      end if;
      Files.Application.Document_Reader.Forget_Selected (Owner);
   end Poll_Selected_Document;

   procedure Poll_Printing
     (Model : in out Files.Model.Window_Model;
      Owner : Files.Application.Window_Key)
   is
      use type Files.Print_Types.Print_Kind;
      Question : constant Files.Print_Types.Print_Job := Files.Model.Printing.Question (Model);
      Job      : constant Files.Print_Types.Print_Job := Files.Model.Printing.Job (Model);
      Ready    : Boolean;
   begin
      if Question.Kind /= Files.Print_Types.Not_Printable then
         declare
            Path  : constant String := To_String (Question.Path);
            Value : Files.Application.Print_Runner.Answer;
         begin
            Files.Application.Print_Runner.Poll_Question (Owner, Path, Question.Kind, Value, Ready);
            if Ready then
               Files.Model.Printing.Set_Answer (Model, Path, Value.Printers, Value.Pages);
            end if;
         end;
      end if;
      if Job.Kind /= Files.Print_Types.Not_Printable then
         declare
            Outcome : Files.Print_Types.Print_Outcome;
         begin
            Files.Application.Print_Runner.Poll_Job (Owner, Job, Outcome, Ready);
            if Ready then
               Files.Model.Printing.Set_Outcome (Model, Outcome);
            end if;
         end;
      end if;
   end Poll_Printing;

   --  Bring the picture of the film previewed up to date: the player's while
   --  it is played, else the one at its place.
   procedure Poll_Film
     (Model   : in out Files.Model.Window_Model;
      Owner   : Files.Application.Window_Key;
      Film    : in out Files.Application.Film_Pictures.Film_View;
      Changed : in out Boolean;
      Holding : Boolean)
   is
      Content : Files.Quick_Look.Quick_Look_Content renames Files.Model.Quick_Look.Content_Of (Model);
      Order   : constant Files.Sound_Types.Sound_Order := Files.Model.Playback.Order (Model);
   begin
      if Film.Path /= Content.Image_Path or else Film.Stamp /= Content.Source_Stamp then
         Film := (Path => Content.Image_Path, Stamp => Content.Source_Stamp, others => <>);
      end if;
      if not Files.Model.Playback.Can_Play (Model) then
         return;
      elsif Files.Model.Playback.Is_Playing (Model) and then not Holding then
         Files.Application.Sound_Player.Take_Picture (Owner, Order, Film, Changed);
      else
         Files.Application.Film_Pictures.Follow_Still
           (Owner, To_String (Film.Path), To_String (Film.Stamp), Order,
            Files.Model.Playback.Position (Model), Holding, Film, Changed);
      end if;
      Files.Model.Playback.Set_Film_Size (Model, Film.Shown.Width, Film.Shown.Height);
   end Poll_Film;

   procedure Poll_Sound
     (Model   : in out Files.Model.Window_Model;
      Owner   : Files.Application.Window_Key;
      Film    : in out Files.Application.Film_Pictures.Film_View;
      Changed : out Boolean;
      Holding : Boolean := False) is
   begin
      Changed := False;
      if not Files.Model.Playback.Is_Shown (Model) then
         Files.Application.Sound_Player.Release (Owner);
         Film := (others => <>);
         return;
      end if;
      if Files.Model.Playback.Needs_Info (Model) then
         declare
            Content : Files.Quick_Look.Quick_Look_Content renames Files.Model.Quick_Look.Content_Of (Model);
            Path    : constant String := To_String (Content.Image_Path);
            Info    : Files.Sound_Types.Sound_Info;
            Ready   : Boolean;
         begin
            Files.Application.Sound_Reader.Poll
              (Owner, Path, Content.Film, To_String (Content.Source_Stamp), Info, Ready);
            if Ready then
               Files.Model.Playback.Set_Info (Model, Path, Info);
            end if;
         end;
      end if;
      declare
         Order  : constant Files.Sound_Types.Sound_Order := Files.Model.Playback.Order (Model);
         Report : Files.Sound_Types.Sound_Report;
      begin
         if Order.Serial = 0 then
            --  Another file's sound was heard until this one was shown.
            Files.Application.Sound_Player.Release (Owner);
         else
            Files.Application.Sound_Player.Follow (Owner, Order, Report);
            Files.Model.Playback.Set_Report (Model, Report, Holding);
         end if;
      end;
      if Files.Model.Playback.Is_Film (Model) then
         Poll_Film (Model, Owner, Film, Changed, Holding);
      else
         Film := (others => <>);
      end if;
   end Poll_Sound;

   procedure Poll_Quick_Look
     (Model   : in out Files.Model.Window_Model;
      Owner   : Files.Application.Window_Key;
      Zooming : Boolean := False)
   is
      use type Files.Quick_Look.Content_Kind;
   begin
      Poll_Selected_Document (Model, Owner);
      if Files.Model.Quick_Look.Is_Open (Model) and then Files.Model.Quick_Look.Content_Of (Model).Document then
         Poll_Document (Model, Owner, Zooming);
         return;
      end if;
      Files.Application.Document_Reader.Forget_Shown (Owner);
      if Files.Model.Quick_Look.Is_Open (Model) then
         declare
            Content : Files.Quick_Look.Quick_Look_Content renames Files.Model.Quick_Look.Content_Of (Model);
            Wanted  : constant Files.Model.Quick_Look.Image_Wanted := Files.Model.Quick_Look.Wanted_Image (Model);
         begin
            if Files.Model.Quick_Look.Wants_Held_Text (Model) then
               declare
                  Path  : constant String := To_String (Content.Image_Path);
                  Text  : Files.File_System.Readable_Text.Text_Read;
                  Ready : Boolean;
               begin
                  Files.Application.Text_Reader.Poll
                    (Owner, Path, To_String (Content.Source_Stamp), Content.Holds, Text, Ready);
                  if Ready then
                     Files.Model.Quick_Look.Set_Held_Text (Model, Path, Text.Lines, Text.Truncated, Text.Entries);
                  end if;
               end;
            end if;
            if Files.Model.Quick_Look.Wants_Line_Count (Model) then
               declare
                  Path   : constant String := To_String (Content.Image_Path);
                  Count  : Natural;
                  Capped : Boolean;
                  Ready  : Boolean;
               begin
                  Files.Application.Line_Counter.Poll
                    (Owner, Path, To_String (Content.Source_Stamp), Count, Capped, Ready);
                  if Ready then
                     Files.Model.Quick_Look.Set_Line_Count (Model, Path, Count, Capped);
                  end if;
               end;
            elsif Content.Kind = Files.Quick_Look.Image_Content
              and then Guikit.Shared_Bytes.Is_Empty (Content.Image_Pixels)
            then
               declare
                  Path  : constant String := To_String (Content.Image_Path);
                  --  The file's revision: a decode (or a failure) of the file
                  --  before a refresh found it rewritten is not this one.
                  Stamp : constant String := To_String (Content.Source_Stamp);
                  Image : Files.Images.Decoded_Image;
                  Ready : Boolean;
                  Asked : Boolean;
               begin
                  Files.Application.Preview_Decoder.Take
                    (Owner, Path, Stamp, Files.Quick_Look.Preview_Side, Image, Ready, Asked);
                  if not Asked then
                     Files.Application.Preview_Decoder.Request (Owner, Path, Stamp, Files.Quick_Look.Preview_Side);
                  elsif Ready and then Image.Available then
                     Files.Model.Quick_Look.Set_Image
                       (Model, Path, Guikit.Shared_Bytes.To_Shared (Image.Pixels), Image.Width, Image.Height,
                        Source_Width => Image.Source_Width, Source_Height => Image.Source_Height);
                  elsif Ready and then Content.Embedded then
                     Files.Model.Quick_Look.Set_No_Picture (Model, Path);
                  end if;
               end;
            elsif Wanted.Wanted and then not Zooming then
               --  Sharp for how large it is shown, or its own size, once the
               --  small preview is in; the decode keeps to the size limits
               --  files reads any image within.
               declare
                  Path  : constant String := To_String (Content.Image_Path);
                  Stamp : constant String := To_String (Content.Source_Stamp);
                  Image : Files.Images.Decoded_Image;
                  Ready : Boolean;
                  Asked : Boolean;
               begin
                  Files.Application.Preview_Decoder.Take (Owner, Path, Stamp, Wanted.Side, Image, Ready, Asked);
                  if not Asked then
                     Files.Application.Preview_Decoder.Request (Owner, Path, Stamp, Wanted.Side);
                  elsif Ready and then Image.Available and then Wanted.Side = Files.Images.Own_Size then
                     Files.Model.Quick_Look.Set_Full_Image
                       (Model, Path, Guikit.Shared_Bytes.To_Shared (Image.Pixels), Image.Width, Image.Height);
                  elsif Ready and then Image.Available then
                     Files.Model.Quick_Look.Set_Image
                       (Model, Path, Guikit.Shared_Bytes.To_Shared (Image.Pixels), Image.Width, Image.Height,
                        Source_Width => Image.Source_Width, Source_Height => Image.Source_Height,
                        Side => Wanted.Side);
                  end if;
               end;
            end if;
         end;
      end if;
   end Poll_Quick_Look;

   --  Ask for every listed folder not measured yet, or forget them all.
   procedure Update_Listing_Totals (Model : in out Files.Model.Window_Model; Wanted : Boolean) is
      Targets : Files.Folder_Size.Target_Vectors.Vector;

      procedure Add (Path : Ada.Strings.Unbounded.Unbounded_String; Listed : Ada.Calendar.Time) is
      begin
         Targets.Append (Files.Folder_Size.Target'(Path => Path, Listed => Listed));
      end Add;

      procedure Set (Scan : in out Files.Folder_Size.Session) is
      begin
         Files.Folder_Size.Measuring.Set_Targets (Scan, Targets);
      end Set;
   begin
      if Folder_Sizes_Paused (Model) or else Files.Model.Listing_Totals.Is_Current (Model, Wanted) then
         return;
      end if;
      Files.Model.Listing_Totals.Retarget (Model, Wanted);
      if Wanted then
         Files.Model.Listing_Totals.For_Each_Unmeasured (Model, Add'Access);
         Files.Model.Listing_Totals.Update_Scan (Model, Set'Access);
      end if;
   end Update_Listing_Totals;

   procedure Poll_Listing_Totals (Model : in out Files.Model.Window_Model; Chosen : Boolean) is
      use type Files.Preference_Types.View_Mode;
      Paused   : constant Boolean := Folder_Sizes_Paused (Model);
      Taken    : Files.Folder_Size.Measurement_Vectors.Vector;
      Counting : Ada.Strings.Unbounded.Unbounded_String;
      So_Far   : Files.File_System_Types.Directory_Size_Result;
      Fresh    : Boolean := False;

      procedure Poll (Scan : in out Files.Folder_Size.Session) is
      begin
         Files.Folder_Size.Measuring.Step (Scan);
         if not Paused then
            Files.Folder_Size.Measuring.Take_Due (Scan, Ada.Real_Time.Clock, Taken);
            Files.Folder_Size.Measuring.Take_Progress (Scan, Counting, So_Far, Fresh);
         end if;
      end Poll;
   begin
      Update_Listing_Totals
        (Model,
         Wanted =>
           Files.Model.Listing_Totals.Space_Is_Shown (Model)
           or else (Chosen and then Files.Model.View_Mode_Of (Model) /= Files.Preference_Types.Large_Icons));
      Files.Model.Listing_Totals.Update_Scan (Model, Poll'Access);
      if not Taken.Is_Empty then
         Files.Model.Listing_Totals.Note (Model, Taken);
      end if;
      if Fresh then
         Files.Model.Listing_Totals.Note_Progress (Model, Counting, So_Far.Total_Bytes);
      end if;
   end Poll_Listing_Totals;

   procedure Poll_Media_Details
     (Model   : in out Files.Model.Window_Model;
      Visible : Files.Preference_Types.Detail_Column_Visibility;
      Owner   : Files.Application.Window_Key)
   is
      use type Files.Preference_Types.View_Mode;
      Found : Files.Media_Facts.Answer_Vectors.Vector;
      Ready : Boolean;
   begin
      Files.Model.Media_Details.Retarget
        (Model,
         Wanted =>
           Files.Model.Sort_Field_Of (Model) in Files.Types.Media_Sort_Field
           or else
             (Files.Model.View_Mode_Of (Model) = Files.Preference_Types.Details
              and then (for some Column in Files.Preference_Types.Media_Detail_Column => Visible (Column))));
      if not Files.Model.Media_Details.Batch (Model).Is_Empty then
         Files.Application.Media_Reader.Poll (Owner, Files.Model.Media_Details.Batch (Model), Found, Ready);
         if Ready then
            Files.Model.Media_Details.Note (Model, Found);
         end if;
      end if;
   end Poll_Media_Details;

   procedure Update_Folder_Size (Model : in out Files.Model.Window_Model) is
   begin
      --  Retargeted once the read or paste is done: the watch poll's read
      --  comes every few seconds, and cancelling here restarted any folder
      --  slower than that from scratch every time, so it never finished.
      if Folder_Sizes_Paused (Model) then
         return;
      end if;
      declare
         Rows      : constant Natural := Files.Model.Rows_Revision (Model);
         Selection : constant Natural := Files.Model.Selection_Revision (Model);
         Current   : Boolean := False;

         procedure Check (Scan : in out Files.Folder_Size.Session) is
         begin
            Current := Files.Folder_Size.Measuring.Targets_Set_For (Scan, Rows, Selection);
         end Check;
      begin
         Files.Model.Folder_Sizes.Update_Scan (Model, Check'Access);
         if Current then
            return;
         end if;
      end;
      --  The helper process performs the recursive subtree walk. Here we only
      --  request selected directories; the frame loop polls for completed totals.
      --  Every selected directory is measured -- for any selection, not only when
      --  the info pane is open -- so both the info pane and the bottom bar's
      --  combined total can count folder contents.
      if Files.Model.Selection.Selected_Count (Model) >= 1
        and then not Files.Model.Selection.Includes_Temporary (Model)
      then
         declare
            --  Each with when it was listed, so a size measured before it
            --  changed is told apart (Files.Model.Folder_Sizes.Note).
            Targets : Files.Folder_Size.Target_Vectors.Vector;

            --  Read in place: a copy of a large selection, on every change.
            procedure Add (Item : Files.Items.Directory_Item) is
            begin
               if Item.Kind = Files.Types.Directory_Item
                 and then not Files.Model.Folder_Sizes.Cached_For (Model, Item.Full_Path)
               then
                  Targets.Append (Files.Folder_Size.Target'(Path => Item.Full_Path, Listed => Item.Modified_Time));
               end if;
            end Add;
         begin
            Files.Model.Folder_Sizes.Prune_To_Selection (Model);
            Files.Model.Selection.For_Each_Selected_Item (Model, Add'Access);
            declare
               Rows      : constant Natural := Files.Model.Rows_Revision (Model);
               Selection : constant Natural := Files.Model.Selection_Revision (Model);

               procedure Retarget (Scan : in out Files.Folder_Size.Session) is
               begin
                  Files.Folder_Size.Measuring.Set_Targets (Scan, Targets);
                  Files.Folder_Size.Measuring.Note_Targets_Set_For (Scan, Rows, Selection);
               end Retarget;
            begin
               Files.Model.Folder_Sizes.Update_Scan (Model, Retarget'Access);
            end;
         end;
      else
         Files.Model.Folder_Sizes.Update_Scan (Model, Files.Folder_Size.Measuring.Abandon'Access);
         --  The selection's sizes only: the listed folders' full sizes are
         --  not the selection's, and forgetting them here measured every
         --  folder again each time the rows changed.
         Files.Model.Folder_Sizes.Clear (Model, Listing_Too => False);
         declare
            --  Read after the clear, which moves the revision: nothing to
            --  measure is a target set too, so the next poll asks for nothing.
            Rows      : constant Natural := Files.Model.Rows_Revision (Model);
            Selection : constant Natural := Files.Model.Selection_Revision (Model);

            procedure Note (Scan : in out Files.Folder_Size.Session) is
            begin
               Files.Folder_Size.Measuring.Note_Targets_Set_For (Scan, Rows, Selection);
            end Note;
         begin
            Files.Model.Folder_Sizes.Update_Scan (Model, Note'Access);
         end;
      end if;
   end Update_Folder_Size;

   procedure Sample_Volume_Space
     (Model : in out Files.Model.Window_Model)
   is
      Now  : constant Ada.Calendar.Time := Ada.Calendar.Clock;
      Path : constant String := Files.Model.Current_Path (Model);
   begin
      if Path = "" then
         --  A view with no folder of its own (Recent) is on no volume: a
         --  capacity query for "" fails here and on Windows may answer for
         --  the working directory's drive. An unchanged unknown touches nothing.
         Files.Model.Status_Samples.Set_Volume_Space (Model, "", (others => <>), Now);
         return;
      end if;
      --  Asked once per folder, before the snapshot is built: matching each
      --  row's path against the stored favorites and labels then asks no
      --  volume.
      if not Files.Model.Status_Samples.Name_Folding_Sampled (Model) then
         Files.Model.Status_Samples.Set_Name_Folding
           (Model, Path, Files.Settings.Path_References.Folding_In (Path));
      end if;
      if not Files.Model.Status_Samples.Volume_Space_Is_Current (Model, Now) then
         declare
            Capacity : constant Hostkit.Metadata.Volume_Capacity := Hostkit.Metadata.Volume_Capacity_Of (Path);
         begin
            Files.Model.Status_Samples.Set_Volume_Space
              (Model,
               Path,
               (Known       => Capacity.Available,
                Free_Bytes  => Capacity.Free_Bytes,
                Total_Bytes => Capacity.Capacity_Bytes),
               Now);
         end;
      end if;
   end Sample_Volume_Space;

   procedure Sample_Host
     (Model : in out Files.Model.Window_Model)
   is
      Now : constant Ada.Calendar.Time := Ada.Calendar.Clock;
   begin
      if not Files.Model.Status_Samples.Host_Is_Current (Model, Now) then
         Files.Model.Status_Samples.Set_Host
           (Model,
            Trash_Available       => Files.File_System.Trash.Trash_Files_Directory /= "",
            Permissions_Supported => Files.File_System.Permissions.Supports_Permissions,
            Ownership_Supported   => Files.File_System.Permissions.Supports_Ownership,
            Sampled               => Now);
      end if;
   end Sample_Host;

   procedure Sample_Account_Names
     (Model : in out Files.Model.Window_Model)
   is
      --  Record Item's owner and group names unless they already are.
      procedure Sample (Item : Files.Items.Directory_Item) is
      begin
         if not Item.Ownership_Available then
            return;
         end if;
         if not Files.Model.Status_Samples.Account_Name_Known
           (Model, Files.File_System_Types.User_Account, Item.Owner_Id)
         then
            Files.Model.Status_Samples.Set_Account_Name
              (Model, Files.File_System_Types.User_Account, Item.Owner_Id,
               Files.File_System.Permissions.User_Name_For_Id (Item.Owner_Id));
         end if;
         if not Files.Model.Status_Samples.Account_Name_Known
           (Model, Files.File_System_Types.Group_Account, Item.Group_Id)
         then
            Files.Model.Status_Samples.Set_Account_Name
              (Model, Files.File_System_Types.Group_Account, Item.Group_Id,
               Files.File_System.Permissions.Group_Name_For_Id (Item.Group_Id));
         end if;
      end Sample;
   begin
      if Files.Model.Status_Samples.Account_Names_Current (Model) then
         return;
      end if;
      --  The same items Build_Snapshot lists in the info pane.
      if Files.Model.Info_Pane.Info_Pane_Is_Open (Model) and then Files.Model.Selection.Selected_Count (Model) > 0 then
         declare
            Items : constant Files.Items.Item_Vectors.Vector :=
              Files.Model.Selection.Selected_Items (Model, Limit => Files.UI_Types.Max_Info_Items);
         begin
            if Items.Is_Empty then
               Sample (Files.Model.Selection.Selected_Item (Model));
            end if;
            for Item of Items loop
               Sample (Item);
            end loop;
         end;
      end if;
      --  After any Set_Account_Name above, so its revision bump is covered.
      Files.Model.Status_Samples.Note_Account_Names_Sampled (Model);
   end Sample_Account_Names;

   procedure Poll_Ready_Thumbnails (Model : in out Files.Model.Window_Model) is
      package Thumbnails renames Files.File_System.Thumbnails;
      --  Checked per pass: each check is a few stats and a hash.
      Checks_Per_Pass : constant := 24;

      Cache : constant String :=
        Thumbnails.Default_Thumbnail_Cache_Directory (Files.Model.Current_Path (Model));

      function Wants (Item : Files.Items.Directory_Item) return Boolean is
        (Thumbnails.Has_Thumbnail
           (Item.Kind, To_String (Item.Filetype), To_String (Item.Name), To_String (Item.Icon_Id)));

      procedure Read (Item : in out Files.Items.Directory_Item; Found : out Boolean) is
         Full      : constant String := To_String (Item.Full_Path);
         Path      : constant String := Thumbnails.Thumbnail_Path_For (Full, Cache);
         Thumbnail : constant Thumbnails.Cached_Thumbnail :=
           Thumbnails.Thumbnail_For_Item
             (Full, Item.Kind, To_String (Item.Filetype), To_String (Item.Name), To_String (Item.Icon_Id),
              Cache, Path, (Generate => False, others => <>));
      begin
         Found := Thumbnail.Loaded;
         if Found then
            Item.Thumbnail_Available := True;
            Item.Thumbnail_Path := To_Unbounded_String (Path);
            Item.Thumbnail_Width := Thumbnail.Width;
            Item.Thumbnail_Height := Thumbnail.Height;
            Item.Thumbnail_Pixels := Guikit.Shared_Bytes.To_Shared (Thumbnail.Pixels);
         end if;
      end Read;

      Attached : Natural;
   begin
      if Files.Jobs.Process.Active (Files.Model.Jobs.Background_Refresh (Model))
        and then not Files.Model.Recent.In_Recent_View (Model)
      then
         Files.Model.Thumbnails.Attach_Ready (Model, Wants'Access, Read'Access, Checks_Per_Pass, Attached);
      end if;
   end Poll_Ready_Thumbnails;

end Files.Application.Window_Polls;
