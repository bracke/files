with Ada.Strings.Fixed;
with Files.Text_Basics;
with Files.Text_Case;
with Files.UI_Types;
with Guikit.Layout;
with Files.Model.Support;

package body Files.Model.Command_Palette is

   use Ada.Strings.Unbounded;
   use Files.Model.Support;

   function Is_Listed
     (Model : Window_Model)
      return Boolean is
     (Model.Command_Palette.Listed_Revision = Model.Revision_Value
      and then (Model.Command_Palette.Mode /= Palette_Prompt
                or else Model.Command_Palette.Listed_Query
                  = Guikit.Command_Palette.Query (Model.Command_Palette.View)));

   procedure List
     (Model    : in out Window_Model;
      Commands : Guikit.Command_Palette.Command_Vectors.Vector) is
   begin
      Guikit.Command_Palette.Set_Commands (Model.Command_Palette.View, Commands);
      Model.Command_Palette.Listed_Revision := Model.Revision_Value;
      Model.Command_Palette.Listed_Query :=
        To_Unbounded_String (Guikit.Command_Palette.Query (Model.Command_Palette.View));
   end List;

   function Selected_Command
     (Model : Window_Model)
      return Files.Commands.Command_Id
   is
      Id : constant Natural := Guikit.Command_Palette.Selected_Id (Model.Command_Palette.View);
   begin
      if Model.Command_Palette.Mode /= Palette_Commands
        or else Id > Files.Commands.Command_Id'Pos (Files.Commands.Command_Id'Last)
      then
         return Files.Commands.No_Command;
      end if;
      return Files.Commands.Command_Id'Val (Id);
   end Selected_Command;

   procedure Relist
     (Model : in out Window_Model) is
   begin
      --  A new revision is not the one listed (Is_Listed), and the window
      --  layer rebuilds an overlay whose model moved.
      Touch_Header (Model);
   end Relist;

   --  The presentation config for the command palette (overlay with shortcuts,
   --  the component owns the filtering).
   --
   --  @param Line_Height Row height in pixels.
   --  @param Title The heading, in the current language ("" for none yet:
   --    Files.Overlays supplies it when it draws).
   --  @param Empty_State What shows when no command matches.
   --  @param Close_Label The close button's accessible name, in the current
   --    language ("" for none yet: Files.Overlays supplies it when it draws).
   --  @param Filter False for a prompt, whose rows are built from the query.
   --  @param Placeholder What the query field shows while empty.
   --  @param Hidden Whether what is typed is not shown (a password).
   --  @return Command-palette component configuration.
   function Palette_Config
     (Line_Height : Positive;
      Title       : String := "";
      Empty_State : String := "";
      Close_Label : String := "";
      Filter      : Boolean := True;
      Placeholder : String := "";
      Hidden      : Boolean := False) return Guikit.Command_Palette.Configuration is
     (Line_Height    => Line_Height,
      Show_Icons     => False,
      Show_Shortcuts => True,
      Overlay        => True,
      Wrap_Selection => True,
      Filter         => Filter,
      Hidden         => Hidden,
      Placeholder    => To_Unbounded_String (Placeholder),
      Empty_State    => To_Unbounded_String (Empty_State),
      Title          => To_Unbounded_String (Title),
      Close_Label    => To_Unbounded_String (Close_Label));

   procedure Open
     (Model : in out Window_Model) is
   begin
      Touch_Header (Model);
      Model.Command_Palette.Open := True;
      Model.Command_Palette.Mode := Palette_Commands;
      Model.Command_Palette.Prompt := No_Prompt;
      Model.Command_Palette.Protected_Archives.Clear;
      Model.Command_Palette.First_Password := Null_Unbounded_String;
      Model.Command_Palette.Differed := False;
      Model.Command_Palette.Addable_Archives.Clear;
      Model.Command_Palette.Entry_Name := Null_Unbounded_String;
      Model.Command_Palette.Archive.Clear;
      Model.Command_Palette.Left_Folder := Null_Unbounded_String;
      Model.Command_Palette.Right_Folder := Null_Unbounded_String;
      Model.Command_Palette.Is_Compared := False;
      Model.Command_Palette.Differences := (others => <>);
      Model.Command_Palette.Archive_Names.Clear;
      Model.Command_Palette.Names_Read := False;
      Model.Command_Palette.Names_Readable := False;
      Model.Command_Palette.Open_With_Targets.Clear;
      Model.Command_Palette.Open_With_Applications.Clear;
      Claim_Overlay_Input (Model);
      --  At the reference line height; With_Panel sets the window's
      --  real one.
      Guikit.Command_Palette.Set_Configuration
        (Model.Command_Palette.View, Palette_Config (Guikit.Layout.Reference_Line_Height));
      Guikit.Command_Palette.Reset (Model.Command_Palette.View);
      --  Every script's letters, as the filter bar folds them: guikit's own
      --  folding knows ASCII and Latin-1 only.
      Guikit.Command_Palette.Set_Folding (Model.Command_Palette.View, Files.Text_Case.Fold_Case'Access);
      --  Nothing from an earlier opening -- another mode's rows -- stays
      --  listed: a choice is resolved only against a list handed over
      --  since (List).
      Guikit.Command_Palette.Set_Commands
        (Model.Command_Palette.View, Guikit.Command_Palette.Command_Vectors.Empty_Vector);
      Model.Focus_Value := Files.UI_Types.Focus_Command_Palette;
   end Open;

   procedure Close
     (Model : in out Window_Model)
     renames Files.Model.Support.Close_Command_Palette;

   procedure Toggle
     (Model : in out Window_Model) is
   begin
      Touch_Header (Model);
      if Model.Command_Palette.Open then
         Close (Model);
      else
         Open (Model);
      end if;
   end Toggle;

   function Is_Open
     (Model : Window_Model)
      return Boolean is
     (Model.Command_Palette.Open);

   function Query (Model : Window_Model) return String is
     (Guikit.Command_Palette.Query (Model.Command_Palette.View));

   procedure Set_Query (Model : in out Window_Model; Text : String) is
   begin
      Touch_Overlay (Model);
      Guikit.Command_Palette.Set_Query (Model.Command_Palette.View, Text);
   end Set_Query;

   procedure Offer_Query (Model : in out Window_Model; Text : String) is
   begin
      Set_Query (Model, Text);
      Guikit.Command_Palette.Select_Query (Model.Command_Palette.View, Cursor => Text'Length, Anchor => 0);
   end Offer_Query;

   procedure Move_Selection (Model : in out Window_Model; Delta_Rows : Integer) is
   begin
      Touch_Overlay (Model);
      Guikit.Command_Palette.Move_Selection (Model.Command_Palette.View, Delta_Rows);
   end Move_Selection;

   procedure Select_First (Model : in out Window_Model) is
   begin
      Touch_Overlay (Model);
      Guikit.Command_Palette.Select_First (Model.Command_Palette.View);
   end Select_First;

   procedure Select_Last (Model : in out Window_Model) is
   begin
      Touch_Overlay (Model);
      Guikit.Command_Palette.Select_Last (Model.Command_Palette.View);
   end Select_Last;

   procedure Page (Model : in out Window_Model; Down : Boolean) is
   begin
      Touch_Overlay (Model);
      Guikit.Command_Palette.Page (Model.Command_Palette.View, Down);
   end Page;

   function Press_Scrollbar (Model : in out Window_Model; X, Y : Integer) return Boolean is
   begin
      return Taken : Boolean do
         Guikit.Command_Palette.Press_Scrollbar (Model.Command_Palette.View, X, Y, Taken);
         if Taken then
            Touch_Overlay (Model);
         end if;
      end return;
   end Press_Scrollbar;

   procedure Drag_Scrollbar (Model : in out Window_Model; Y : Integer) is
   begin
      Touch_Overlay (Model);
      Guikit.Command_Palette.Drag_Scrollbar (Model.Command_Palette.View, Y);
   end Drag_Scrollbar;

   function Click (Model : in out Window_Model; X : Integer; Y : Integer) return Boolean is
      Clicked : constant Boolean :=
        Guikit.Command_Palette.Click (Model.Command_Palette.View, X, Y);
   begin
      if Clicked then
         Touch_Overlay (Model);
      end if;
      return Clicked;
   end Click;

   function Selected_Id (Model : Window_Model) return Natural is
     (Guikit.Command_Palette.Selected_Id (Model.Command_Palette.View));

   function Result_Count (Model : Window_Model) return Natural is
     (Guikit.Command_Palette.Result_Count (Model.Command_Palette.View));

   function Mode_Of
     (Model : Window_Model)
      return Palette_Mode is
     (Model.Command_Palette.Mode);

   procedure Open_With
     (Model        : in out Window_Model;
      Targets      : Files.Types.String_Vectors.Vector;
      Applications : Files.Desktop_Application_Types.Application_Vectors.Vector) is
   begin
      --  Open resets the mode and the stored lists: set them after it.
      Open (Model);
      Model.Command_Palette.Mode := Palette_Open_With;
      Model.Command_Palette.Open_With_Targets := Targets;
      Model.Command_Palette.Open_With_Applications := Applications;
   end Open_With;

   procedure Open_Prompt (Model : in out Window_Model; Kind : Prompt_Kind) is
   begin
      --  Open resets the mode: set it after.
      Open (Model);
      Model.Command_Palette.Mode := Palette_Prompt;
      Model.Command_Palette.Prompt := Kind;
      Guikit.Command_Palette.Set_Configuration
        (Model.Command_Palette.View, Palette_Config
           (Guikit.Layout.Reference_Line_Height, Filter => False,
            Hidden => Kind in Prompt_Password | New_Password_Prompt));
   end Open_Prompt;

   procedure Open_Search_Prompt
     (Model     : in out Window_Model;
      Kind      : Prompt_Kind;
      Suggested : String;
      Subject   : String;
      Taken     : Files.Types.String_Vectors.Vector) is
   begin
      Open_Prompt (Model, Kind);
      Model.Command_Palette.Subject := To_Unbounded_String (Subject);
      Model.Command_Palette.Taken := Taken;
      Set_Query (Model, Suggested);
   end Open_Search_Prompt;

   procedure Open_Own_Prompt
     (Model : in out Window_Model;
      Kind  : Prompt_Kind;
      Known : Files.Settings.Own_Command_Vectors.Vector) is
   begin
      Open_Prompt (Model, Kind);
      Model.Command_Palette.Own_Commands := Known;
   end Open_Own_Prompt;

   function Own_Commands (Model : Window_Model) return Files.Settings.Own_Command_Vectors.Vector is
     (Model.Command_Palette.Own_Commands);

   procedure Open_Note_Prompt (Model : in out Window_Model; Note : String) is
   begin
      Open_Prompt (Model, Prompt_Note);
      Set_Query (Model, Note);
   end Open_Note_Prompt;

   procedure Ask_Password
     (Model      : in out Window_Model;
      Archives   : Files.Items.Item_Vectors.Vector;
      Wrong      : Boolean;
      Entry_Name : String := "") is
   begin
      Open_Prompt (Model, Prompt_Password);
      Model.Command_Palette.Protected_Archives := Archives;
      Model.Command_Palette.Was_Wrong := Wrong;
      Model.Command_Palette.Entry_Name := To_Unbounded_String (Entry_Name);
   end Ask_Password;

   function Protected_Archives (Model : Window_Model) return Files.Items.Item_Vectors.Vector is
     (if Prompt_Of (Model) = Prompt_Password then Model.Command_Palette.Protected_Archives
      else Files.Items.Item_Vectors.Empty_Vector);

   function Protected_Entry (Model : Window_Model) return String is
     (if Prompt_Of (Model) = Prompt_Password then To_String (Model.Command_Palette.Entry_Name) else "");

   procedure Ask_Archive_Entry (Model : in out Window_Model; Archive : Files.Items.Directory_Item) is
   begin
      Open_Prompt (Model, Prompt_Extract_Entry);
      Model.Command_Palette.Archive.Append (Archive);
   end Ask_Archive_Entry;

   function Entry_Archive (Model : Window_Model) return Files.Items.Item_Vectors.Vector is
     (if Prompt_Of (Model) = Prompt_Extract_Entry then Model.Command_Palette.Archive
      else Files.Items.Item_Vectors.Empty_Vector);

   function Names_Wanted_Of (Model : Window_Model) return String is
     (if Is_Open (Model) and then Prompt_Of (Model) in Prompt_Extract_Entry | Prompt_Sound_Field
        and then not Model.Command_Palette.Names_Read and then not Model.Command_Palette.Archive.Is_Empty
      then To_String (Model.Command_Palette.Archive.First_Element.Full_Path) else "");

   procedure Set_Archive_Names
     (Model    : in out Window_Model;
      Names    : Files.Types.String_Vectors.Vector;
      Readable : Boolean) is
   begin
      if Names_Wanted_Of (Model) /= "" then
         Model.Command_Palette.Archive_Names := Names;
         Model.Command_Palette.Names_Read := True;
         Model.Command_Palette.Names_Readable := Readable;
         Relist (Model);
      end if;
   end Set_Archive_Names;

   procedure Ask_Sound_Field (Model : in out Window_Model; Song : Files.Items.Directory_Item) is
   begin
      Open_Prompt (Model, Prompt_Sound_Field);
      Model.Command_Palette.Archive.Append (Song);
   end Ask_Sound_Field;

   function Song_Of (Model : Window_Model) return Files.Items.Item_Vectors.Vector is
     (if Prompt_Of (Model) in Prompt_Sound_Field | Prompt_Sound_Value then Model.Command_Palette.Archive
      else Files.Items.Item_Vectors.Empty_Vector);

   function Song_Says (Model : Window_Model; Field : Files.Media_Facts.Sound_Field) return String is
      Index : constant Positive := Files.Media_Facts.Sound_Field'Pos (Field) + 1;
   begin
      return
        (if Index <= Model.Command_Palette.Archive_Names.Last_Index
         then To_String (Model.Command_Palette.Archive_Names (Index)) else "");
   end Song_Says;

   procedure Ask_Sound_Value (Model : in out Window_Model; Field : Files.Media_Facts.Sound_Field) is
      Song : constant Files.Items.Item_Vectors.Vector := Song_Of (Model);
      Says : constant String := Song_Says (Model, Field);
   begin
      Open_Prompt (Model, Prompt_Sound_Value);
      Model.Command_Palette.Archive := Song;
      Model.Command_Palette.Entry_Name := To_Unbounded_String (Field'Image);
      Offer_Query (Model, Says);
   end Ask_Sound_Value;

   function Asked_Field (Model : Window_Model) return Files.Media_Facts.Sound_Field is
     (Files.Media_Facts.Sound_Field'Value (To_String (Model.Command_Palette.Entry_Name)));

   procedure Ask_Sync (Model : in out Window_Model; Left, Right : String) is
   begin
      Open_Prompt (Model, Prompt_Sync_Folders);
      Model.Command_Palette.Left_Folder := To_Unbounded_String (Left);
      Model.Command_Palette.Right_Folder := To_Unbounded_String (Right);
   end Ask_Sync;

   function Left_Folder (Model : Window_Model) return String is (To_String (Model.Command_Palette.Left_Folder));

   function Right_Folder (Model : Window_Model) return String is (To_String (Model.Command_Palette.Right_Folder));

   function Wants_Comparison (Model : Window_Model) return Boolean is
     (Is_Open (Model) and then Prompt_Of (Model) = Prompt_Sync_Folders
      and then not Model.Command_Palette.Is_Compared);

   procedure Set_Comparison (Model : in out Window_Model; Found : Files.Folder_Differences.Comparison) is
   begin
      if Wants_Comparison (Model) then
         Model.Command_Palette.Differences := Found;
         Model.Command_Palette.Is_Compared := True;
         Relist (Model);
      end if;
   end Set_Comparison;

   function Comparison_Of (Model : Window_Model) return Files.Folder_Differences.Comparison is
     (Model.Command_Palette.Differences);

   function Names_Are_Unreadable (Model : Window_Model) return Boolean is
     (Model.Command_Palette.Names_Read and then not Model.Command_Palette.Names_Readable);

   function Matching_Entries (Model : Window_Model; Limit : Positive) return Files.Types.String_Vectors.Vector is
      Wanted : constant String := Files.Text_Case.Fold_Case (Files.Text_Basics.Trim_Blanks (Query (Model)));
      Result : Files.Types.String_Vectors.Vector;
   begin
      for Name of Model.Command_Palette.Archive_Names loop
         exit when Natural (Result.Length) >= Limit;
         if Wanted = ""
           or else Ada.Strings.Fixed.Index (Files.Text_Case.Fold_Case (To_String (Name)), Wanted) > 0
         then
            Result.Append (Name);
         end if;
      end loop;
      return Result;
   end Matching_Entries;

   procedure Ask_Template
     (Model     : in out Window_Model;
      Templates : Files.Items.Item_Vectors.Vector;
      Folder    : String) is
   begin
      Open_Prompt (Model, Prompt_Template);
      Model.Command_Palette.Templates := Templates;
      Model.Command_Palette.Templates_Folder := To_Unbounded_String (Folder);
   end Ask_Template;

   function Templates_Folder (Model : Window_Model) return String is
     (To_String (Model.Command_Palette.Templates_Folder));

   --  Those of Items whose names hold what is typed, in any case.
   function Matching
     (Model : Window_Model; Items : Files.Items.Item_Vectors.Vector)
      return Files.Items.Item_Vectors.Vector
   is
      Wanted : constant String := Files.Text_Case.Fold_Case (Files.Text_Basics.Trim_Blanks (Query (Model)));
      Result : Files.Items.Item_Vectors.Vector;
   begin
      for Item of Items loop
         if Wanted = ""
           or else Ada.Strings.Fixed.Index (Files.Text_Case.Fold_Case (To_String (Item.Name)), Wanted) > 0
         then
            Result.Append (Item);
         end if;
      end loop;
      return Result;
   end Matching;

   function Matching_Templates (Model : Window_Model) return Files.Items.Item_Vectors.Vector is
     (Matching (Model, Model.Command_Palette.Templates));

   procedure Keep_First_Password (Model : in out Window_Model; Password : String) is
   begin
      Open_Prompt (Model, Prompt_Of (Model));
      Model.Command_Palette.First_Password := To_Unbounded_String (Password);
   end Keep_First_Password;

   procedure Ask_New_Password_Again (Model : in out Window_Model) is
   begin
      Open_Prompt (Model, Prompt_Of (Model));
      Model.Command_Palette.Differed := True;
   end Ask_New_Password_Again;

   function First_Password (Model : Window_Model) return String is
     (if Prompt_Of (Model) in New_Password_Prompt then To_String (Model.Command_Palette.First_Password) else "");

   function Passwords_Differed (Model : Window_Model) return Boolean is
     (Prompt_Of (Model) in New_Password_Prompt and then Model.Command_Palette.Differed);

   procedure Ask_Archive_To_Add_To (Model : in out Window_Model; Archives : Files.Items.Item_Vectors.Vector) is
   begin
      Open_Prompt (Model, Prompt_Add_To_Archive);
      Model.Command_Palette.Addable_Archives := Archives;
   end Ask_Archive_To_Add_To;

   function Matching_Archives (Model : Window_Model) return Files.Items.Item_Vectors.Vector is
     (Matching (Model, Model.Command_Palette.Addable_Archives));

   function Password_Was_Wrong (Model : Window_Model) return Boolean is
     (Prompt_Of (Model) = Prompt_Password and then Model.Command_Palette.Was_Wrong);

   function Prompt_Subject (Model : Window_Model) return String is
     (if Prompt_Of (Model) = Prompt_Rename_Search then To_String (Model.Command_Palette.Subject) else "");

   function Typed_Name (Model : Window_Model) return String is (Files.Text_Basics.Trim_Blanks (Query (Model)));

   function Name_Is_Taken (Model : Window_Model) return Boolean is
     (for some Name of Model.Command_Palette.Taken => To_String (Name) = Typed_Name (Model));

   function Prompt_Of (Model : Window_Model) return Prompt_Kind is
     (if Model.Command_Palette.Mode = Palette_Prompt then Model.Command_Palette.Prompt else No_Prompt);

   function Open_With_Targets
     (Model : Window_Model)
      return Files.Types.String_Vectors.Vector is
     (Model.Command_Palette.Open_With_Targets);

   function Open_With_Applications
     (Model : Window_Model)
      return Files.Desktop_Application_Types.Application_Vectors.Vector is
     (Model.Command_Palette.Open_With_Applications);

   procedure Focus_Input
     (Model : in out Window_Model) is
   begin
      Touch_Header (Model);
      if Model.Command_Palette.Open then
         Reset_Type_Ahead (Model);
         Model.Focus_Value := Files.UI_Types.Focus_Command_Palette;
      end if;
   end Focus_Input;

   procedure With_Panel
     (Model       : in out Window_Model;
      Line_Height : Positive;
      Title       : String;
      Empty_State : String;
      Close_Label : String;
      Placeholder : String;
      Draw        : not null access procedure (Palette : in out Guikit.Command_Palette.Palette)) is
   begin
      --  The component keeps the query and selection across these.
      Guikit.Command_Palette.Set_Configuration
        (Model.Command_Palette.View,
         Palette_Config
           (Line_Height, Title, Empty_State, Close_Label,
            Filter      => Model.Command_Palette.Mode /= Palette_Prompt,
            Placeholder => Placeholder,
            Hidden      => Prompt_Of (Model) in Prompt_Password | New_Password_Prompt));
      Draw (Model.Command_Palette.View);
   end With_Panel;

end Files.Model.Command_Palette;
