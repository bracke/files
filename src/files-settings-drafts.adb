with Files.Settings.Action_Tokens;
with Ada.Strings.Unbounded;
with Files.Text_Basics;

package body Files.Settings.Drafts is

   use Ada.Strings.Unbounded;

   function Trim (Text : String) return String renames Files.Text_Basics.Trim_Blanks;

   function Make_Draft
     (Settings : Settings_Model)
      return Settings_Draft is separate;

   procedure Normalize_Draft
     (Draft : in out Settings_Draft) is separate;

   function Refresh_Draft
     (Draft  : Settings_Draft;
      Before : Settings_Model;
      After  : Settings_Model)
      return Settings_Draft
   is
      use type Shortcut_Override_Vectors.Vector;
      Result : Settings_Draft := Draft;

      --  Whether the other change rebound Command.
      function Rebound (Command : UString) return Boolean is
        (Command_Rebound (Before.Shortcut_Overrides, After.Shortcut_Overrides, Command));
   begin
      --  Shortcuts merge per command, as the scalars below merge per
      --  setting: a command the other change rebound takes its binding,
      --  every other keeps what the pane holds, an edit included.
      if Before.Shortcut_Overrides /= After.Shortcut_Overrides then
         Result.Shortcut_Overrides.Clear;
         for Override of Draft.Shortcut_Overrides loop
            if not Rebound (Override.Command) then
               Result.Shortcut_Overrides.Append (Override);
            end if;
         end loop;
         for Override of After.Shortcut_Overrides loop
            if Rebound (Override.Command) then
               Result.Shortcut_Overrides.Append (Override);
            end if;
         end loop;
      end if;
      for Setting in Scalar_Setting loop
         if Is_Pane_Setting (Setting) then
            declare
               Now : constant String := Scalar_Text (After, Setting);
            begin
               if Scalar_Text (Before, Setting) /= Now then
                  Result.Scalars (Setting) := To_Unbounded_String (Now);
               end if;
            end;
         end if;
      end loop;
      return Result;
   end Refresh_Draft;

   function Draft_Mapping_Vectors_Are_Aligned
     (Draft : Settings_Draft)
      return Boolean is
   begin
      return (for all Editor of Draft.Mappings => Natural (Editor.Keys.Length) = Natural (Editor.Values.Length));
   end Draft_Mapping_Vectors_Are_Aligned;

   --  A mapping key in the form the settings file stores it.
   function Draft_Mapping_Key_Text
     (Kind : Mapping_Kind;
      Key  : UString)
      return String is
   begin
      case Kind is
         when Filetype_Mapping =>
            return Files.File_Types.Normalize_Extension (To_String (Key));
         when Icon_Mapping =>
            return Trim (To_String (Key));
         when Open_Action_Mapping =>
            return Action_Tokens.Normalize_Action_Token (To_String (Key));
      end case;
   end Draft_Mapping_Key_Text;

   --  The error a mapping of Kind reports for a key or value it refuses.
   function Mapping_Error_Key (Kind : Mapping_Kind) return String is
     (case Kind is
         when Filetype_Mapping | Icon_Mapping => "error.settings.invalid_mapping",
         when Open_Action_Mapping => "error.settings.invalid_open_action");

   function Draft_Mapping_Key_Error
     (Draft : Settings_Draft)
      return String is separate;

   function Draft_Mapping_Value_Error
     (Draft : Settings_Draft)
      return String is separate;

   --  Return Draft with each mapping editor's selected key/value merged into
   --  its row vectors: replacing the row whose normalized key matches (which
   --  also writes that key in its normal form), or appended as a new row. The
   --  settings pane keeps its selected fields on a row of its own (typing into
   --  an empty group starts one), so an appended row comes only from a draft
   --  built elsewhere with fields that name no row. An edit with an empty key
   --  and value is not a row. Draft_Settings_Text and Apply_Draft both read
   --  the merged rows.
   function With_Pending_Rows
     (Draft : Settings_Draft)
      return Settings_Draft
   is
      Result : Settings_Draft := Draft;

      procedure Upsert (Kind : Mapping_Kind) is
         Editor   : Mapping_Editor renames Result.Mappings (Kind);
         Key_Text : constant String := Draft_Mapping_Key_Text (Kind, Editor.Key);
      begin
         if Length (Editor.Key) = 0 and then Length (Editor.Value) = 0 then
            return;
         end if;

         for Index in 1 .. Natural (Editor.Keys.Length) loop
            if Draft_Mapping_Key_Text (Kind, Editor.Keys.Element (Index)) = Key_Text then
               Editor.Keys.Replace_Element (Index, To_Unbounded_String (Key_Text));
               Editor.Values.Replace_Element (Index, Editor.Value);
               return;
            end if;
         end loop;

         Editor.Keys.Append (To_Unbounded_String (Key_Text));
         Editor.Values.Append (Editor.Value);
      end Upsert;
   begin
      for Kind in Mapping_Kind loop
         Upsert (Kind);
      end loop;
      return Result;
   end With_Pending_Rows;

   function Draft_Settings_Text
     (Draft : Settings_Draft)
      return String
 is separate;

   function Validate_Draft
     (Draft : Settings_Draft)
      return Settings_Parse_Result is separate;

   function Draft_After_Save
     (Draft : Settings_Draft;
      Saved : Settings_Model)
      return Settings_Draft is separate;

   function Apply_Draft
     (Settings : Settings_Model;
      Draft    : Settings_Draft)
      return Settings_Parse_Result
 is separate;

   function Reset_Draft_To_Defaults return Settings_Draft is
   begin
      return Make_Draft (Default_Settings);
   end Reset_Draft_To_Defaults;

end Files.Settings.Drafts;
