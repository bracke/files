with Files.Settings.Drafts;
with Files.Preference_Types;
with Ada.Strings;
with Ada.Strings.Unbounded;

with Files.Commands;
with Files.Commands.Keymap_Settings;
with Files.Diagnostics;
with Files.Icon_Themes;
with Files.Localization;
with Files.Model.Settings_Pane;
with Files.Types;
with Files.Text_Basics;

package body Files.Overlays.Settings_Form is

   use Ada.Strings.Unbounded;
   subtype UString is Ada.Strings.Unbounded.Unbounded_String;
   package SP renames Guikit.Settings_Panel;
   use type SP.Change_Kind;
   use all type Files.Settings.Scalar_Setting;
   use type Files.Commands.Command_Id;

   Shortcut_Key_Prefix : constant String := "shortcut.";

   --  The days the pane offers to keep what is in the trash.
   Trash_Spans : constant array (1 .. 5) of Positive := [7, 30, 60, 90, 365];

   type Form_Key_Text is access constant String;
   function "+" (Text : String) return Form_Key_Text is (new String'(Text));

   --  The form field that edits each scalar setting; "" for the settings the
   --  pane does not show. Fields builds its rows and Apply reads changes back
   --  through this one table, so a row and its handling cannot drift apart.
   Form_Keys : constant array (Files.Settings.Scalar_Setting) of Form_Key_Text :=
     [Default_View_Mode_Setting         => +"settings.view",
      Show_Hidden_Files_Setting         => +"settings.hidden_files",
      Show_File_Extensions_Setting      => +"settings.show_extensions",
      Sort_Field_Setting                => +"settings.sort",
      Sort_Ascending_Setting            => +"settings.sort_ascending",
      Theme_Setting                     => +"settings.theme",
      Syntax_Theme_Setting              => +"settings.syntax_theme",
      Icon_Theme_Setting                => +"settings.icon_theme",
      Font_Choice_Setting                 => +"settings.font",
      Font_Pixel_Size_Setting           => +"settings.font_pixel_size",
      Use_System_Default_Opener_Setting => +"settings.system_opener",
      Check_Copies_Setting              => +"settings.check_copies",
      Trash_Days_Setting                => +"settings.trash_days",
      Group_By_Setting                  => +"settings.grouping",
      Detail_Column_Modified_Setting    => +"settings.column.modified",
      Detail_Column_Size_Setting        => +"settings.column.size",
      Detail_Column_Filetype_Setting    => +"settings.column.type",
      Detail_Column_Created_Setting     => +"settings.column.created",
      Detail_Column_Permissions_Setting => +"settings.column.permissions",
      Detail_Column_Dimensions_Setting  => +"settings.column.dimensions",
      Detail_Column_Length_Setting      => +"settings.column.length",
      Detail_Column_Artist_Setting      => +"settings.column.artist",
      Detail_Column_Taken_Setting       => +"settings.column.taken",
      others                            => +""];

   function Form_Key (Setting : Files.Settings.Scalar_Setting) return String is (Form_Keys (Setting).all);

   --  Whether Key is the form field of a scalar setting.
   function Is_Form_Scalar (Key : String) return Boolean is
     (Key /= "" and then (for some Setting in Files.Settings.Scalar_Setting => Form_Key (Setting) = Key));

   --  The scalar setting whose form field is Key.
   function Form_Scalar (Key : String) return Files.Settings.Scalar_Setting
     with Pre => Is_Form_Scalar (Key);

   function Form_Scalar (Key : String) return Files.Settings.Scalar_Setting is
   begin
      for Setting in Files.Settings.Scalar_Setting loop
         if Form_Key (Setting) = Key then
            return Setting;
         end if;
      end loop;
      raise Program_Error;
   end Form_Scalar;

   function U (S : String) return Unbounded_String renames To_Unbounded_String;
   function L (Key : String) return Unbounded_String is (U (Files.Localization.Text (Key)));
   function Img (N : Natural) return String renames Files.Text_Basics.Natural_Text;

   --  The form fields of each mapping editor: its button row, its key and
   --  value text fields and their help. Fields builds a group's rows and
   --  Apply reads its changes back through this one table.
   type Mapping_Form is record
      Buttons, Key_Field, Value_Field, Key_Help, Value_Help : Form_Key_Text;
   end record;

   Mapping_Forms : constant array (Files.Settings.Mapping_Kind) of Mapping_Form :=
     [Files.Settings.Filetype_Mapping =>
        (Buttons => +"form.filetype.buttons",
         Key_Field => +"settings.filetype_extension", Value_Field => +"settings.filetype_value",
         Key_Help => +"settings.help.filetype_extension", Value_Help => +"settings.help.filetype_value"),
      Files.Settings.Icon_Mapping =>
        (Buttons => +"form.icon.buttons",
         Key_Field => +"settings.icon_filetype", Value_Field => +"settings.icon_value",
         Key_Help => +"settings.help.icon_filetype", Value_Help => +"settings.help.icon_value"),
      Files.Settings.Open_Action_Mapping =>
        (Buttons => +"form.open_action.buttons",
         Key_Field => +"settings.open_action_token", Value_Field => +"settings.open_action_command",
         Key_Help => +"settings.help.open_action_token", Value_Help => +"settings.help.open_action_command")];

   procedure Add_Entry (Editor : in out Files.Settings.Mapping_Editor);

   --  Replace the selected entry's key or value (keeping the sync field and its
   --  vector element consistent; Set_Draft normalizes the rest). Typing into a
   --  group with no entries starts its first one, rather than an edit that
   --  names no row and is dropped.
   procedure Set_Entry
     (Editor      : in out Files.Settings.Mapping_Editor;
      Editing_Key : Boolean;
      New_Value   : UString) is
   begin
      if Editor.Keys.Is_Empty and then Length (New_Value) > 0 then
         Add_Entry (Editor);
      end if;
      if Editing_Key then
         Editor.Key := New_Value;
         if Editor.Index in 1 .. Natural (Editor.Keys.Length) then
            Editor.Keys.Replace_Element (Editor.Index, New_Value);
         end if;
      else
         Editor.Value := New_Value;
         if Editor.Index in 1 .. Natural (Editor.Values.Length) then
            Editor.Values.Replace_Element (Editor.Index, New_Value);
         end if;
      end if;
   end Set_Entry;

   procedure Add_Entry (Editor : in out Files.Settings.Mapping_Editor) is
   begin
      Editor.Keys.Append (Null_Unbounded_String);
      Editor.Values.Append (Null_Unbounded_String);
      Editor.Index := Natural (Editor.Keys.Length);
      Editor.Key   := Null_Unbounded_String;
      Editor.Value := Null_Unbounded_String;
   end Add_Entry;

   --  Show the selected row in the key and value fields, or clear them when
   --  no row is selected.
   procedure Show_Selected (Editor : in out Files.Settings.Mapping_Editor) is
   begin
      if Editor.Index in 1 .. Natural (Editor.Keys.Length) then
         Editor.Key   := Editor.Keys.Element (Editor.Index);
         Editor.Value := Editor.Values.Element (Editor.Index);
      else
         Editor.Key   := Null_Unbounded_String;
         Editor.Value := Null_Unbounded_String;
      end if;
   end Show_Selected;

   procedure Remove_Entry (Editor : in out Files.Settings.Mapping_Editor) is
   begin
      if Editor.Index in 1 .. Natural (Editor.Keys.Length) then
         Editor.Keys.Delete (Editor.Index);
         if Editor.Index <= Natural (Editor.Values.Length) then
            Editor.Values.Delete (Editor.Index);
         end if;
      end if;
      Editor.Index := Natural'Min (Editor.Index, Natural (Editor.Keys.Length));
      Show_Selected (Editor);
   end Remove_Entry;

   --  Page the selected entry to the neighbouring one (wrapping), syncing the
   --  key/value fields to the new selection.
   procedure Navigate_Entry (Editor : in out Files.Settings.Mapping_Editor; Forward : Boolean) is
      Count : constant Natural := Natural (Editor.Keys.Length);
   begin
      if Count = 0 then
         Editor.Index := 0;
      elsif Editor.Index < 1 then
         Editor.Index := 1;
      elsif Forward then
         Editor.Index := (if Editor.Index >= Count then 1 else Editor.Index + 1);
      else
         Editor.Index := (if Editor.Index <= 1 then Count else Editor.Index - 1);
      end if;
      Show_Selected (Editor);
   end Navigate_Entry;

   --  Apply a mapping-group button (add / remove / prev / next) to a group.
   procedure Group_Button (Editor : in out Files.Settings.Mapping_Editor; Button : String) is
   begin
      if Button = "add" then
         Add_Entry (Editor);
      elsif Button = "remove" then
         Remove_Entry (Editor);
      elsif Button = "prev" then
         Navigate_Entry (Editor, Forward => False);
      elsif Button = "next" then
         Navigate_Entry (Editor, Forward => True);
      end if;
   end Group_Button;

   --  Whether Key is a mapping editor's key or value field: Kind is that
   --  editor, Is_Key whether it is the key field.
   function Mapping_Field
     (Key    : String;
      Kind   : out Files.Settings.Mapping_Kind;
      Is_Key : out Boolean)
      return Boolean is
   begin
      Kind   := Files.Settings.Mapping_Kind'First;
      Is_Key := False;
      for Each in Files.Settings.Mapping_Kind loop
         if Key = Mapping_Forms (Each).Key_Field.all or else Key = Mapping_Forms (Each).Value_Field.all then
            Kind   := Each;
            Is_Key := Key = Mapping_Forms (Each).Key_Field.all;
            return True;
         end if;
      end loop;
      return False;
   end Mapping_Field;

   --  Whether Key is a mapping editor's button row; Kind is that editor.
   function Mapping_Buttons (Key : String; Kind : out Files.Settings.Mapping_Kind) return Boolean is
   begin
      Kind := Files.Settings.Mapping_Kind'First;
      for Each in Files.Settings.Mapping_Kind loop
         if Key = Mapping_Forms (Each).Buttons.all then
            Kind := Each;
            return True;
         end if;
      end loop;
      return False;
   end Mapping_Buttons;

   function Fields
     (Draft : Files.Settings.Settings_Draft)
      return SP.Field_Vectors.Vector
   is separate;

   --  Route a captured chord (Combo, empty to unbind) to the command named by a
   --  "shortcut.<identifier>" field Key, in the keymap the draft's Overrides
   --  describe, by the keymap's rules (Files.Commands.Rebind); the live
   --  keymap changes only when a save of the draft is accepted. Applied is
   --  set when the binding changed; Conflict is set instead when a
   --  different command's primary binding is the chord (the binding is
   --  left untouched).
   procedure Apply_Shortcut
     (Overrides : in out Files.Settings.Shortcut_Override_Vectors.Vector;
      Field_Key : String;
      Combo     : String;
      Applied   : out Boolean;
      Conflict  : out Boolean)
   is
      Id  : Files.Commands.Command_Id := Files.Commands.No_Command;
      Map : Files.Commands.Keymap := Files.Commands.Keymap_Settings.Keymap_Of (Overrides);
   begin
      Applied  := False;
      Conflict := False;
      if Field_Key'Length > Shortcut_Key_Prefix'Length
        and then Field_Key (Field_Key'First .. Field_Key'First + Shortcut_Key_Prefix'Length - 1)
                 = Shortcut_Key_Prefix
      then
         Id := Files.Commands.Id_For_Identifier
                 (Field_Key (Field_Key'First + Shortcut_Key_Prefix'Length .. Field_Key'Last));
      end if;
      if Id = Files.Commands.No_Command then
         return;
      end if;

      case Files.Commands.Rebind (Map, Id, Files.Commands.Parse_Shortcut (Combo)) is
         when Files.Commands.Conflict =>
            Conflict := True;
         when Files.Commands.Rebound =>
            Overrides := Files.Commands.Keymap_Settings.Overrides_Of (Map);
            Applied := True;
      end case;
   end Apply_Shortcut;

   function Refresh_Draft
     (Draft  : Files.Settings.Settings_Draft;
      Before : Files.Settings.Settings_Model;
      After  : Files.Settings.Settings_Model)
      return Files.Settings.Settings_Draft
   is
      use type Files.Settings.Shortcut_Override_Vectors.Vector;
      Result : Files.Settings.Settings_Draft := Files.Settings.Drafts.Refresh_Draft (Draft, Before, After);
      Clash  : Boolean;
   begin
      if Before.Shortcut_Overrides = After.Shortcut_Overrides then
         return Result;
      end if;
      Files.Commands.Keymap_Settings.Rebind_Edits
        (Merged => Result.Shortcut_Overrides,
         Draft  => Draft.Shortcut_Overrides,
         Before => Before.Shortcut_Overrides,
         After  => After.Shortcut_Overrides,
         Clash  => Clash);
      if Clash then
         Result.Valid     := False;
         Result.Error_Key := To_Unbounded_String ("settings.shortcut.conflict");
      end if;
      return Result;
   end Refresh_Draft;

   --  A full return to defaults: the draft's shortcut overrides go too (the
   --  default draft has none), so the save that follows persists the default
   --  keymap (no [shortcuts] section) and puts it in force.
   function Reset_To_Defaults return Files.Settings.Settings_Draft is
     (Files.Settings.Drafts.Reset_Draft_To_Defaults);

   function Needs_Save
     (Saved   : Files.Settings.Settings_Model;
      Applied : Files.Settings.Settings_Model)
      return Boolean
   is
   begin
      return not Files.Settings.Same_Content (Saved, Applied);
   end Needs_Save;

   --  Apply a change emitted by the panel to a draft. Reset (to the
   --  defaults, dropping every shortcut override), add and remove re-check
   --  the draft (its Valid and Error_Key say what holds now) and ask for a
   --  save when it is valid and Needs_Save against Saved; Prev/Next only
   --  page. A toggle, choice, number or captured shortcut asks for a save,
   --  which re-checks the draft; a text edit does not (the controller saves
   --  it on commit). Only a re-check or a save changes the draft's error.
   --
   --  @param Draft The draft to update.
   --  @param Change The change the panel produced.
   --  @param Saved The settings as saved.
   --  @param Rechecked Set when the draft was re-checked (reset, add, remove).
   --  @return True when the caller should save.
   function Apply
     (Draft     : in out Files.Settings.Settings_Draft;
      Change    : Guikit.Settings_Panel.Change;
      Saved     : Files.Settings.Settings_Model;
      Rechecked : out Boolean)
      return Boolean
   is
      D        : Files.Settings.Settings_Draft renames Draft;
      Key      : constant String  := To_String (Change.Key);
      Val      : constant UString := Change.Value;
      Save     : Boolean := False;
      Conflict : Boolean := False;
      Kind     : Files.Settings.Mapping_Kind;
      Is_Key   : Boolean;
   begin
      Rechecked := False;
      case Change.Kind is
         when SP.No_Change =>
            return False;

         when SP.Value_Changed =>
            if Is_Form_Scalar (Key) then
               D.Scalars (Form_Scalar (Key)) := Val;
               Save := True;
            elsif Mapping_Field (Key, Kind, Is_Key) then
               Set_Entry (D.Mappings (Kind), Editing_Key => Is_Key, New_Value => Val);
            elsif Key'Length > Shortcut_Key_Prefix'Length
              and then Files.Text_Basics.Starts_With (Key, Shortcut_Key_Prefix)
            then
               Apply_Shortcut (D.Shortcut_Overrides, Key, To_String (Val), Applied => Save, Conflict => Conflict);
            else
               --  Every value field Fields builds is handled above; one that
               --  is not is a form out of step with this, so it is traced.
               Files.Diagnostics.Trace ("Files.Overlays.Settings_Form", "unhandled_field=" & Key);
            end if;
            --  A change that is saved is checked by that save, which reports
            --  what it finds; a text edit is checked when Enter commits it,
            --  and until then the draft's error stands.
            if Save then
               D.Valid     := True;
               D.Error_Key := Null_Unbounded_String;
            end if;
            if Conflict then
               --  Report the clash in the footer; the row visually reverts on the
               --  next rebuild because the draft's binding was left unchanged.
               D.Valid     := False;
               D.Error_Key := U ("settings.shortcut.conflict");
            end if;

         when SP.Button_Pressed =>
            declare
               Button        : constant String := To_String (Val);
               Is_Reset      : constant Boolean := Key = "form.actions" and then Button = "reset";
            begin
               if Is_Reset then
                  D := Reset_To_Defaults;
               elsif Mapping_Buttons (Key, Kind) then
                  Group_Button (D.Mappings (Kind), Button);
               end if;
               --  Prev/Next only page the selection: no save, and an error
               --  the draft shows still holds. Reset, add and remove change
               --  rows, so the draft is checked again, and saved when valid
               --  and the file would hold something else -- compared with
               --  what it holds, not with the draft before the button, which
               --  may carry text edits not yet saved. Reset also drops the
               --  shortcut overrides, which Needs_Save weighs with the rest.
               --  One Apply_Draft (it validates the draft) does both.
               if Is_Reset or else Button = "add" or else Button = "remove" then
                  declare
                     Applied : constant Files.Settings.Settings_Parse_Result :=
                       Files.Settings.Drafts.Apply_Draft (Saved, D);
                  begin
                     Rechecked := True;
                     D.Valid := Applied.Success;
                     D.Error_Key := (if Applied.Success then Null_Unbounded_String else Applied.Error_Key);
                     Save := Applied.Success and then Needs_Save (Saved, Applied.Settings);
                  end;
               end if;
            end;
      end case;

      return Save;
   end Apply;

   procedure Begin_Edit
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model)
   is
      Draft : Files.Settings.Settings_Draft := Files.Settings.Drafts.Make_Draft (Settings);
   begin
      Files.Settings.Drafts.Normalize_Draft (Draft);
      Files.Model.Settings_Pane.Begin_Edit (Model, Draft, Fields (Draft), Saved => Settings);
   end Begin_Edit;

   procedure Set_Draft
     (Model : in out Files.Model.Window_Model;
      Draft : Files.Settings.Settings_Draft)
   is
      Normalized : Files.Settings.Settings_Draft := Draft;
   begin
      Files.Settings.Drafts.Normalize_Draft (Normalized);
      Files.Model.Settings_Pane.Set_Draft (Model, Normalized, Fields (Normalized));
   end Set_Draft;

   function Apply_Change
     (Model  : in out Files.Model.Window_Model;
      Change : Guikit.Settings_Panel.Change)
      return Boolean
   is
      Draft     : Files.Settings.Settings_Draft := Files.Model.Settings_Pane.Draft_Of (Model);
      Save      : Boolean;
      Rechecked : Boolean;
   begin
      if Change.Kind = SP.No_Change then
         return False;
      end if;
      Save := Apply (Draft, Change, Files.Model.Settings_Pane.Saved_Of (Model), Rechecked);
      Set_Draft (Model, Draft);
      --  The error line says what the re-check found, as Enter's check
      --  does; a save that follows reports for itself.
      if Rechecked and then not Save then
         Files.Model.Set_Error (Model, (if Draft.Valid then "" else To_String (Draft.Error_Key)));
      end if;
      return Save;
   end Apply_Change;

   function Reset_Draft
     (Model : in out Files.Model.Window_Model)
      return Boolean is
     (Apply_Change
        (Model,
         (Kind  => SP.Button_Pressed,
          Key   => To_Unbounded_String ("form.actions"),
          Value => To_Unbounded_String ("reset"))));

   procedure Mark_Saved
     (Model    : in out Files.Model.Window_Model;
      Settings : Files.Settings.Settings_Model) is
   begin
      Files.Model.Settings_Pane.Set_Saved (Model, Settings);
   end Mark_Saved;

end Files.Overlays.Settings_Form;
