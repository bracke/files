with Files.Settings.Own_Commands;
with Files.Settings.Path_References;
with Ada.Calendar;
with Files.Text_Case;
with Files.Model.Network;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;

with Files.Commands;
with Files.Commands.Status;
with Files.Folder_Differences;
with Files.Items;
with Files.Localization;
with Files.Model.Command_Palette;
with Files.Model.Rename;
with Files.Model.Selection;
with Files.Name_Parts;
with Files.Prompts;
with Files.Types;

package body Files.Overlays.Command_Palette is
   use Ada.Strings.Unbounded;
   use type Files.Model.Palette_Mode;

   function Localized (Key : String) return Unbounded_String is
     (if Key = "" then Null_Unbounded_String else To_Unbounded_String (Files.Localization.Text (Key)));

   --  One row of a prompt: Label, Description under it, and whether Enter
   --  does it.
   function Row (Id : Natural; Label : String; Description : String; Enabled : Boolean)
                 return Guikit.Command_Palette.Command is
     (Id          => Id,
      Identifier  => Null_Unbounded_String,
      Label       => To_Unbounded_String (Label),
      Description => To_Unbounded_String (Description),
      Shortcut    => Null_Unbounded_String,
      Enabled     => Enabled,
      Icon        => Guikit.Command_Palette.No_Icon);

   --  Count without Ada's leading space.
   function Image (Count : Natural) return String is
     (Ada.Strings.Fixed.Trim (Natural'Image (Count), Ada.Strings.Left));

   function Sound_Field_Key (Field : Files.Media_Facts.Sound_Field) return String is
     (case Field is
         when Files.Media_Facts.Title   => "prompt.sound.field.title",
         when Files.Media_Facts.Artist  => "prompt.sound.field.artist",
         when Files.Media_Facts.Album   => "prompt.sound.field.album",
         when Files.Media_Facts.Genre   => "prompt.sound.field.genre",
         when Files.Media_Facts.Year    => "prompt.sound.field.year",
         when Files.Media_Facts.Comment => "prompt.sound.field.comment");

   function Offered_Shape (Id : Natural) return String is
     (case Id is
         when 1      => "1:1",
         when 2      => "4:3",
         when 3      => "3:2",
         when 4      => "16:9",
         when 5      => "9:16",
         when others => "");

   function Offered_Mode (Id : Natural) return String is
     (case Id is when 1 => "600", when 2 => "644", when 3 => "664", when others => "");

   --  Mode as a list shows it: rw-r--r--.
   function Mode_Words (Mode : Natural) return String is
      Result : String := "rwxrwxrwx";
   begin
      for Place in Result'Range loop
         if Mode / 2 ** (Result'Last - Place) mod 2 = 0 then
            Result (Place) := '-';
         end if;
      end loop;
      return Result;
   end Mode_Words;

   --  At most this many renamed names are shown under a rename's first row.
   Preview_Limit : constant := 200;

   --  At most this many of the files in an archive are listed at once.
   Entry_Limit : constant := 500;

   --  A prompt's rows, from what was typed: the first is what Enter does.
   function Prompt_Rows (Model : Files.Model.Window_Model) return Guikit.Command_Palette.Command_Vectors.Vector is
      use type Files.Model.Prompt_Kind;
      use type Files.Prompts.Rename_Problem;
      Query  : constant String := Files.Model.Command_Palette.Query (Model);
      Result : Guikit.Command_Palette.Command_Vectors.Vector;
   begin
      case Files.Model.Command_Palette.Prompt_Of (Model) is
         when Files.Model.Prompt_Select_Matching =>
            if Query /= "" then
               declare
                  Count : constant Natural := Files.Model.Selection.Matching_Count (Model, Query);
               begin
                  Result.Append
                    (Row (1,
                          Files.Localization.Text ("prompt.select_matching.count", "count", Image (Count)),
                          Files.Localization.Text ("prompt.select_matching.hint"), Count > 0));
               end;
            end if;
         when Files.Model.Prompt_Rename_Many =>
            declare
               Names   : constant Files.Types.String_Vectors.Vector := Files.Model.Rename.Selected_Names (Model);
               Problem : Files.Prompts.Rename_Problem;
               Renamed : constant Files.Types.String_Vectors.Vector :=
                 Files.Prompts.Renamed (Names, Query, Files.Model.Rename.Folder_Names (Model), Problem);
            begin
               Result.Append
                 (Row (1,
                       (case Problem is
                           when Files.Prompts.No_Problem =>
                              Files.Localization.Text
                                ("prompt.rename_many.count", "count", Image (Natural (Names.Length))),
                           when Files.Prompts.Rename_Empty => Files.Localization.Text ("prompt.rename_many.empty"),
                           when Files.Prompts.Rename_Invalid => Files.Localization.Text ("prompt.rename_many.invalid"),
                           when Files.Prompts.Rename_Duplicate =>
                              Files.Localization.Text ("prompt.rename_many.duplicate"),
                           when Files.Prompts.Rename_Taken => Files.Localization.Text ("prompt.rename_many.taken")),
                       Files.Localization.Text ("prompt.rename_many.hint"),
                       Problem = Files.Prompts.No_Problem));
               for Index in Names.First_Index .. Natural'Min (Names.Last_Index, Preview_Limit) loop
                  Result.Append
                    (Row (Index + 1,
                          Files.Localization.Joined
                            ("prompt.rename_many.preview", To_String (Names (Index)), To_String (Renamed (Index))),
                          "", False));
               end loop;
            end;
         when Files.Model.Prompt_Connect_Server =>
            declare
               Address : constant String := Files.Prompts.Server_Address (Query);
               Known   : constant Files.Types.String_Vectors.Vector := Files.Model.Network.Known_Servers (Model);
               Folded  : constant String := Files.Text_Case.Fold_Case (Query);
            begin
               --  Row 1 is what was typed; row 1 + N the Nth server known,
               --  those that hold what was typed.
               if Query /= "" then
                  Result.Append
                    (Row (1,
                          (if Address = "" then Files.Localization.Text ("prompt.connect_server.invalid")
                           else Files.Localization.Text ("prompt.connect_server.address", "name", Address)),
                          Files.Localization.Text ("prompt.connect_server.hint"), Address /= ""));
               end if;
               for Index in Known.First_Index .. Known.Last_Index loop
                  if Query = ""
                    or else Ada.Strings.Fixed.Index (Files.Text_Case.Fold_Case (To_String (Known (Index))), Folded) > 0
                  then
                     Result.Append
                       (Row (Index + 1, To_String (Known (Index)),
                             Files.Localization.Text ("prompt.connect_server.known"), True));
                  end if;
               end loop;
            end;
         when Files.Model.Prompt_Save_Search | Files.Model.Prompt_Rename_Search =>
            declare
               Saving : constant Boolean :=
                 Files.Model.Command_Palette.Prompt_Of (Model) = Files.Model.Prompt_Save_Search;
               Name   : constant String := Files.Model.Command_Palette.Typed_Name (Model);
               Taken  : constant Boolean := Files.Model.Command_Palette.Name_Is_Taken (Model);
            begin
               --  A name another search has: Enter alone does nothing, and
               --  the row below, chosen, replaces that one.
               if Name = "" then
                  null;
               elsif Taken then
                  Result.Append
                    (Row (1, Files.Localization.Text ("prompt.save_search.taken", "name", Name),
                          (if Saving then Files.Localization.Text ("prompt.save_search.taken_hint") else ""), False));
                  if Saving then
                     Result.Append
                       (Row (Replace_Row, Files.Localization.Text ("prompt.save_search.replace", "name", Name),
                             Files.Localization.Text ("prompt.save_search.replace_hint"), True));
                  end if;
               else
                  Result.Append
                    (Row (1,
                          Files.Localization.Text
                            ((if Saving then "prompt.save_search.name" else "prompt.rename_search.name"),
                             "name", Name),
                          Files.Localization.Text
                            (if Saving then "prompt.save_search.hint" else "prompt.rename_search.hint"), True));
               end if;
            end;
         when Files.Model.Prompt_Password =>
            declare
               Name : constant String :=
                 To_String (Files.Model.Command_Palette.Protected_Archives (Model).First_Element.Name);
            begin
               Result.Append
                 (if Query /= "" then
                     Row (1, Files.Localization.Text ("prompt.password.extract", "name", Name),
                          Files.Localization.Text ("prompt.password.hint"), True)
                  else
                     Row (1,
                          Files.Localization.Text
                            ((if Files.Model.Command_Palette.Password_Was_Wrong (Model) then "prompt.password.wrong"
                              else "prompt.password.needed"), "name", Name),
                          "", False));
            end;
         when Files.Model.Prompt_Extract_Entry =>
            declare
               Archives : constant Files.Items.Item_Vectors.Vector :=
                 Files.Model.Command_Palette.Entry_Archive (Model);
               Names    : constant Files.Types.String_Vectors.Vector :=
                 Files.Model.Command_Palette.Matching_Entries (Model, Entry_Limit);
            begin
               if Files.Model.Command_Palette.Names_Are_Unreadable (Model) then
                  Result.Append (Row (1, Files.Localization.Text ("prompt.extract_entry.unreadable"), "", False));
               elsif Files.Model.Command_Palette.Names_Wanted_Of (Model) /= "" then
                  Result.Append
                    (Row (1,
                          Files.Localization.Text
                            ("prompt.extract_entry.reading", "name", To_String (Archives.First_Element.Name)),
                          "", False));
               else
                  for Index in 1 .. Names.Last_Index loop
                     declare
                        Name  : constant String := To_String (Names (Index));
                        --  A folder's slash stays at its own name.
                        Slash : constant Natural :=
                          Ada.Strings.Fixed.Index (Name (Name'First .. Name'Last - 1), "/", Ada.Strings.Backward);
                     begin
                        Result.Append
                          (Row (Index, Name (Natural'Max (Slash, Name'First - 1) + 1 .. Name'Last),
                                (if Slash = 0 then "" else Name (Name'First .. Slash)), True));
                     end;
                  end loop;
               end if;
            end;
         when Files.Model.Prompt_Template =>
            declare
               Templates : constant Files.Items.Item_Vectors.Vector :=
                 Files.Model.Command_Palette.Matching_Templates (Model);
               Folder    : constant String := Files.Model.Command_Palette.Templates_Folder (Model);
            begin
               for Index in 1 .. Templates.Last_Index loop
                  Result.Append (Row (Index, To_String (Templates (Index).Name), "", True));
               end loop;
               if Templates.Is_Empty and then Query = "" then
                  Result.Append
                    (Row (1, Files.Localization.Text ("prompt.template.none"),
                          (if Folder = "" then ""
                           else Files.Localization.Text ("prompt.template.where", "path", Folder)),
                          False));
               end if;
            end;
         when Files.Model.New_Password_Prompt =>
            declare
               Again : constant Boolean := Files.Model.Command_Palette.First_Password (Model) /= "";
            begin
               Result.Append
                 (Row (1,
                       Files.Localization.Text
                         (if Query = "" then
                            (if Again then "prompt.new_password.again"
                             elsif Files.Model.Command_Palette.Passwords_Differed (Model)
                             then "prompt.new_password.differed"
                             else "prompt.new_password.choose")
                          elsif Again then "prompt.new_password.compress"
                          else "prompt.new_password.next"),
                       Files.Localization.Text
                         (if Files.Model.Command_Palette.Prompt_Of (Model) = Files.Model.Prompt_Encrypt
                          then "prompt.encrypt.hint" else "prompt.new_password.hint"),
                       Query /= ""));
            end;
         when Files.Model.Prompt_Add_To_Archive =>
            declare
               Archives : constant Files.Items.Item_Vectors.Vector :=
                 Files.Model.Command_Palette.Matching_Archives (Model);
            begin
               for Index in 1 .. Archives.Last_Index loop
                  Result.Append (Row (Index, To_String (Archives (Index).Name), "", True));
               end loop;
               if Archives.Is_Empty and then Query = "" then
                  Result.Append
                    (Row (1, Files.Localization.Text ("prompt.add_archive.none"),
                          Files.Localization.Text ("prompt.add_archive.which"), False));
               end if;
            end;
         when Files.Model.Prompt_Verify_Checksum =>
            declare
               Name : constant String := Files.Prompts.Checksum_Name (Files.Prompts.Checksum_Digits (Query));
            begin
               Result.Append
                 (Row (1,
                       (if Name = ""
                        then Files.Localization.Text
                               (if Query = "" then "prompt.verify_checksum.empty" else "prompt.verify_checksum.invalid")
                        else Files.Localization.Text ("prompt.verify_checksum.compare", "name", Name)),
                       Files.Localization.Text ("prompt.verify_checksum.hint"), Name /= ""));
            end;
         when Files.Model.Prompt_Run_Command | Files.Model.Prompt_Forget_Command =>
            declare
               Running : constant Boolean :=
                 Files.Model.Command_Palette.Prompt_Of (Model) = Files.Model.Prompt_Run_Command;
               Known   : constant Files.Settings.Own_Command_Vectors.Vector :=
                 Files.Model.Command_Palette.Own_Commands (Model);
               Typed   : constant Files.Settings.Own_Command := Files.Settings.Own_Commands.Typed (Query);
               Folded  : constant String := Files.Text_Case.Fold_Case (Query);
            begin
               --  The ones there are, each the place it has among them; what
               --  is typed is a new one, under them.
               for Index in 1 .. Known.Last_Index loop
                  if Query = ""
                    or else Ada.Strings.Fixed.Index
                      (Files.Text_Case.Fold_Case (To_String (Known (Index).Name)), Folded) > 0
                  then
                     Result.Append (Row (Index, To_String (Known (Index).Name), To_String (Known (Index).Line), True));
                  end if;
               end loop;
               if Running and then Files.Settings.Own_Commands.Is_Valid (Typed) then
                  Result.Append
                    (Row (New_Own_Row,
                          Files.Localization.Text ("prompt.own.run", "name", To_String (Typed.Line)),
                          Files.Localization.Text ("prompt.own.hint", "name", To_String (Typed.Name)), True));
               elsif Result.Is_Empty then
                  Result.Append
                    (Row (New_Own_Row,
                          Files.Localization.Text (if Running then "prompt.own.empty" else "prompt.own.none"),
                          (if Running then Files.Localization.Text ("prompt.own.fields") else ""), False));
               end if;
            end;
         when Files.Model.Prompt_Note =>
            declare
               Note : constant String := Files.Model.Command_Palette.Typed_Name (Model);
            begin
               Result.Append
                 (Row (1,
                       Files.Localization.Text
                         (if Note = "" then "prompt.note.none"
                          elsif Files.Settings.Path_References.Can_Keep_Note (Note) then "prompt.note.keep"
                          else "prompt.note.too_long"),
                       Files.Localization.Text ("prompt.note.hint"),
                       Note = "" or else Files.Settings.Path_References.Can_Keep_Note (Note)));
            end;
         when Files.Model.Prompt_Change_Date =>
            declare
               Value : Ada.Calendar.Time;
               Valid : constant Boolean := Files.Prompts.Typed_Time (Query, Value);
            begin
               Result.Append
                 (Row (1,
                       (if Valid
                        then Files.Localization.Text ("prompt.change_date.set", "name", Files.Prompts.Time_Text (Value))
                        else Files.Localization.Text ("prompt.change_date.invalid")),
                       Files.Localization.Text ("prompt.change_date.hint"), Valid));
            end;
         when Files.Model.Prompt_Resize_Pictures =>
            declare
               Size : constant Files.Prompts.Picture_Size := Files.Prompts.Typed_Picture_Size (Query);

               --  A size that is often wanted, offered while nothing is typed.
               procedure Offer (Id : Positive; Text : String) is
               begin
                  Result.Append
                    (Row (Id, Files.Localization.Text ("prompt.resize.percent", "name", Text),
                          Files.Localization.Text ("prompt.resize.copy"), True));
               end Offer;
            begin
               case Size.Kind is
                  when Files.Prompts.No_Size =>
                     if Query = "" then
                        Offer (1, "50%");
                        Offer (2, "25%");
                     else
                        Result.Append (Row (1, Files.Localization.Text ("prompt.resize.invalid"), "", False));
                     end if;
                  when Files.Prompts.Percent =>
                     Offer (1, Image (Size.Width) & "%");
                  when Files.Prompts.Longest_Side =>
                     Result.Append
                       (Row (1, Files.Localization.Text ("prompt.resize.longest", "name", Image (Size.Width)),
                             Files.Localization.Text ("prompt.resize.copy"), True));
                  when Files.Prompts.Fit_Within =>
                     Result.Append
                       (Row (1,
                             Files.Localization.Text
                               ("prompt.resize.within", "name", Image (Size.Width) & " × " & Image (Size.Height)),
                             Files.Localization.Text ("prompt.resize.copy"), True));
               end case;
            end;
         when Files.Model.Prompt_Crop_Pictures =>
            declare
               use Files.Prompts;
               Area : constant Crop_Area := Typed_Crop (Query);

               --  One row: Key's text with Name in it.
               procedure Offer (Id : Positive; Key, Name : String) is
               begin
                  Result.Append
                    (Row (Id, Files.Localization.Text (Key, "name", Name),
                          Files.Localization.Text ("prompt.resize.copy"), True));
               end Offer;

               function Extent return String is (Image (Area.Width) & " × " & Image (Area.Height));
            begin
               case Area.Kind is
                  when No_Crop =>
                     if Query = "" then
                        for Id in 1 .. Shape_Count loop
                           Offer (Id, "prompt.crop.shape", Offered_Shape (Id));
                        end loop;
                     else
                        Result.Append (Row (1, Files.Localization.Text ("prompt.crop.invalid"), "", False));
                     end if;
                  when Shape  => Offer (1, "prompt.crop.shape", Image (Area.Width) & ":" & Image (Area.Height));
                  when Middle => Offer (1, "prompt.crop.middle", Extent);
                  when Placed =>
                     Offer (1, "prompt.crop.placed",
                            Extent & " + " & Image (Area.Left) & " + " & Image (Area.Top));
               end case;
            end;
         when Files.Model.Prompt_Take_Pages =>
            declare
               use Files.Prompts;
               Choice : constant Page_Choice := Typed_Pages (Query);

               procedure Offer (Id : Positive; Text, Kept_In : String) is
               begin
                  Result.Append (Row (Id, Text, Files.Localization.Text (Kept_In), True));
               end Offer;
            begin
               if Query = "" or else Choice.Kind = Each_Page then
                  Offer (1, Files.Localization.Text ("prompt.pages.each"), "prompt.pages.folder");
               elsif Choice.Kind = No_Pages then
                  Result.Append (Row (1, Files.Localization.Text ("prompt.pages.invalid"), "", False));
               else
                  if Choice.Kind = One_Document then
                     Offer (1, Files.Localization.Text ("prompt.pages.one", "name", Query), "prompt.pages.beside");
                  end if;
                  if Natural (Choice.Ranges.Length) > 1 then
                     Offer (2, Files.Localization.Text ("prompt.pages.parts"), "prompt.pages.folder");
                  end if;
               end if;
            end;
         when Files.Model.Prompt_Tree_Permissions =>
            declare
               Mode : Natural;
            begin
               if Files.Prompts.Typed_Mode (Query, Mode) then
                  Result.Append
                    (Row (1, Files.Localization.Text ("prompt.permissions.set", "name", Mode_Words (Mode)),
                          Files.Localization.Text ("prompt.permissions.hint"), True));
               elsif Query = "" then
                  for Id in 1 .. Mode_Count loop
                     Result.Append
                       (Row (Id,
                             Files.Localization.Text
                               (case Id is
                                   when 1      => "prompt.permissions.private",
                                   when 2      => "prompt.permissions.readable",
                                   when others => "prompt.permissions.group"),
                             Files.Localization.Text ("prompt.permissions.hint"), True));
                  end loop;
               else
                  Result.Append (Row (1, Files.Localization.Text ("prompt.permissions.invalid"), "", False));
               end if;
            end;
         when Files.Model.Prompt_Erase =>
            Result.Append
              (Row (1,
                    Files.Localization.Text
                      ("prompt.erase.confirm", "count", Image (Files.Model.Selection.Selected_Count (Model))),
                    Files.Localization.Text ("prompt.erase.hint"), True));
         when Files.Model.Prompt_Sound_Field =>
            declare
               Song : constant String :=
                 (if Files.Model.Command_Palette.Song_Of (Model).Is_Empty then ""
                  else To_String (Files.Model.Command_Palette.Song_Of (Model).First_Element.Name));
            begin
               if Files.Model.Command_Palette.Names_Are_Unreadable (Model) then
                  Result.Append (Row (1, Files.Localization.Text ("prompt.sound.unsupported"), "", False));
               elsif Files.Model.Command_Palette.Names_Wanted_Of (Model) /= "" then
                  Result.Append (Row (1, Files.Localization.Text ("prompt.extract_entry.reading", "name", Song),
                                      "", False));
               else
                  for Field in Files.Media_Facts.Sound_Field loop
                     declare
                        Says : constant String := Files.Model.Command_Palette.Song_Says (Model, Field);
                     begin
                        Result.Append
                          (Row (Files.Media_Facts.Sound_Field'Pos (Field) + 1,
                                Files.Localization.Text (Sound_Field_Key (Field)),
                                (if Says = "" then Files.Localization.Text ("prompt.sound.none") else Says), True));
                     end;
                  end loop;
               end if;
            end;
         when Files.Model.Prompt_Sound_Value =>
            Result.Append
              (Row (1,
                    (if Query = ""
                     then Files.Localization.Text
                            ("prompt.sound.remove", "name",
                             Files.Localization.Text
                               (Sound_Field_Key (Files.Model.Command_Palette.Asked_Field (Model))))
                     else Files.Localization.Text
                            (Sound_Field_Key (Files.Model.Command_Palette.Asked_Field (Model)))),
                    Query, True));
         when Files.Model.Prompt_Sync_Folders =>
            declare
               use Files.Folder_Differences;
               Found : constant Comparison := Files.Model.Command_Palette.Comparison_Of (Model);
               Left  : constant String := Files.Name_Parts.Leaf_Of (Files.Model.Command_Palette.Left_Folder (Model));
               Right : constant String := Files.Name_Parts.Leaf_Of (Files.Model.Command_Palette.Right_Folder (Model));

               --  Bring Target up to date from Source.
               procedure Offer (Id : Positive; Target, Source : String; Way : Direction) is
                  Count : constant Natural := Copied_Count (Found, Way);
               begin
                  Result.Append
                    (Row (Id,
                          (if Way = Both_Ways then Files.Localization.Text ("prompt.sync.both")
                           else Files.Localization.Text
                                  ("prompt.sync.update",
                                   Files.Localization.Argument_List'
                                     [(To_Unbounded_String ("name"), To_Unbounded_String (Target)),
                                    (To_Unbounded_String ("source"), To_Unbounded_String (Source))])),
                          (if Count = 0 then Files.Localization.Text ("prompt.sync.nothing")
                           else Files.Localization.Text ("prompt.sync.copies", "count", Image (Count))),
                          Count > 0));
               end Offer;
            begin
               if Files.Model.Command_Palette.Wants_Comparison (Model) then
                  Result.Append (Row (1, Files.Localization.Text ("prompt.sync.comparing"), "", False));
               elsif not Found.Read then
                  Result.Append (Row (1, Files.Localization.Text ("prompt.sync.unread"), "", False));
               elsif Found.Entries.Is_Empty and then Found.Is_Whole then
                  Result.Append (Row (1, Files.Localization.Text ("prompt.sync.same"), "", False));
               else
                  Result.Append
                    (Row (1,
                          Files.Localization.Text
                            ("prompt.sync.show", "count", Image (Natural (Found.Entries.Length))),
                          (if Found.Is_Whole then "" else Files.Localization.Text ("prompt.sync.incomplete")), True));
                  Offer (2, Target => Right, Source => Left, Way => To_Right);
                  Offer (3, Target => Left, Source => Right, Way => To_Left);
                  Offer (4, Target => "", Source => "", Way => Both_Ways);
               end if;
            end;
         when Files.Model.No_Prompt =>
            null;
      end case;
      return Result;
   end Prompt_Rows;

   function Commands
     (Model        : Files.Model.Window_Model;
      Mode         : Files.Model.Palette_Mode;
      Applications : Files.Desktop_Applications.Application_Vectors.Vector)
      return Guikit.Command_Palette.Command_Vectors.Vector
   is
      Result : Guikit.Command_Palette.Command_Vectors.Vector;
   begin
      if Mode = Files.Model.Palette_Prompt then
         return Prompt_Rows (Model);
      elsif Mode = Files.Model.Palette_Open_With then
         declare
            Index : Natural := 0;
         begin
            for App of Applications loop
               Index := Index + 1;
               Result.Append
                 (Guikit.Command_Palette.Command'
                    (Id          => Index,
                     Identifier  => App.Exec,
                     Label       => App.Name,
                     Description => App.Exec,
                     Shortcut    => Null_Unbounded_String,
                     Enabled     => True,
                     Icon        => Guikit.Command_Palette.No_Icon));
            end loop;
         end;
      else
         for Id in Files.Commands.Registered_Command_Id loop
            --  The own commands are in their prompt, by their names.
            if Files.Commands.Command_Palette_Visible (Id) and then Id not in Files.Commands.Own_Command_Id then
               Result.Append
                 (Guikit.Command_Palette.Command'
                    (Id          => Files.Commands.Command_Id'Pos (Id),
                     --  Searched, never shown: the command's name and every
                     --  spelling of its shortcuts ("ctrl+p", "option+...", the
                     --  secondary one), so typing a shortcut finds it.
                     Identifier  =>
                       To_Unbounded_String
                         (Files.Commands.Identifier (Id) & ASCII.HT & Files.Commands.Shortcut_Search_Text (Id)),
                     Label       => Localized (Files.Commands.Name_Key (Id)),
                     Description => Localized (Files.Commands.Description_Key (Id)),
                     Shortcut    =>
                       To_Unbounded_String
                         (Files.Commands.Shortcut_Display_Text (Files.Commands.Shortcut_For (Id))),
                     Enabled     => Files.Commands.Status.Is_Enabled (Id, Model),
                     Icon        => Guikit.Command_Palette.No_Icon));
            end if;
         end loop;
      end if;
      return Result;
   end Commands;

   procedure Ensure_Listed (Model : in out Files.Model.Window_Model) is
   begin
      if not Files.Model.Command_Palette.Is_Listed (Model) then
         Files.Model.Command_Palette.List
           (Model,
            Commands
              (Model,
               Files.Model.Command_Palette.Mode_Of (Model),
               Files.Model.Command_Palette.Open_With_Applications (Model)));
      end if;
   end Ensure_Listed;

end Files.Overlays.Command_Palette;
