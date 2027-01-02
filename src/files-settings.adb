with Files.Path_Checks;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;

with Guikit.Utf8;
with Files.Text_Basics;
with Files.Text_Case;
use Files.Text_Basics;

package body Files.Settings is
   use Ada.Strings.Unbounded;

   --  Stamps for Restamp, process-wide: settings are parsed on worker tasks
   --  too. Never zero, which only the untouched empty store has.
   protected Stamps is
      procedure Next (Stamp : out Positive);
   private
      Last : Natural := 0;
   end Stamps;

   protected body Stamps is
      procedure Next (Stamp : out Positive) is
      begin
         Last := (if Last = Natural'Last then 1 else Last + 1);
         Stamp := Last;
      end Next;
   end Stamps;

   procedure Restamp (Store : in out Path_Store) is
      Stamp : Positive;
   begin
      Stamps.Next (Stamp);
      Store.Stamp := Stamp;
   end Restamp;

   --  Settings are persistent user input.  Bound both their serialized size
   --  and the number of heap-owning objects a compact file can create.
   Max_Settings_Line_Bytes      : constant Natural := 64 * 1024;
   Max_Settings_Entries         : constant Natural := 4_096;
   Max_Parsed_Action_Arguments  : constant Natural := 256;

   --  A row the settings form just added and the user has not filled in yet
   --  (empty key and value). It is neither a validation error nor saved, so
   --  pressing Add does not block every other setting until it is completed.
   function Blank_Row
     (Keys   : String_Vectors.Vector;
      Values : String_Vectors.Vector;
      Index  : Positive)
      return Boolean is
     (Length (Keys.Element (Index)) = 0
      and then (Index > Natural (Values.Length) or else Length (Values.Element (Index)) = 0));

   --  The settings file is line-oriented, so a path holding a line break
   --  cannot round-trip: written raw it splits into a bogus line that fails
   --  the next load. Such paths (legal on POSIX) are simply not persisted.
   function Persistent_Path_Is_Valid (Path : String) return Boolean is
   begin
      return Path /= ""
        and then Files.Path_Checks.Nul_Free (Path)
        and then not Contains_Line_Break (Path);
   end Persistent_Path_Is_Valid;

   function Listing_Options_Of
     (Settings : Settings_Model)
      return Files.Types.Listing_Options is
   begin
      return
        (Show_Hidden    => Settings.Show_Hidden_Files,
         Sort_Field     => Settings.Sort_Field_Value,
         Sort_Ascending => Settings.Sort_Ascending);
   end Listing_Options_Of;

   function Same_Listing
     (Left, Right : Settings_Model;
      Recent_View : Boolean)
      return Boolean
   is
      use type Files.Types.Listing_Options;
      use type String_Maps.Map;
      use type String_Vectors.Vector;
   begin
      return Listing_Options_Of (Left) = Listing_Options_Of (Right)
        and then Left.Extension_Filetypes = Right.Extension_Filetypes
        and then Left.Icon_Mappings = Right.Icon_Mappings
        and then (not Recent_View or else Left.Paths.Recent = Right.Paths.Recent);
   end Same_Listing;

   --  Keys are file-format tokens, not user-visible text.
   type Key_Text is access constant String;

   function "+" (Text : String) return Key_Text is (new String'(Text));

   --  The legacy theme booleans of [settings], read only when a file has no
   --  "theme" key: high contrast wins over light.
   type Legacy_Theme_Flag is (Legacy_High_Contrast, Legacy_Light);

   --  The settings-file key of each legacy theme boolean.
   Legacy_Theme_Keys : constant array (Legacy_Theme_Flag) of Key_Text :=
     [Legacy_High_Contrast => +"high_contrast_theme",
      Legacy_Light         => +"light_theme"];

   --  How the settings pane holds a scalar setting. Pane_Required slots are
   --  always written into the draft validation text, so an empty value is
   --  rejected; Pane_Optional slots are written only when non-empty, so an
   --  empty value keeps the default.
   type Scalar_Descriptor is record
      --  The settings-file key.
      Key          : Key_Text;
      --  The diagnostic for a rejected value; empty when every value is
      --  accepted (out-of-range numbers are clamped or reset instead).
      Error_Key    : Key_Text;
      --  Whether the value is written through Action_Token_Text (quoted when
      --  it holds blanks or quotes, or is empty).
      Quoted       : Boolean := False;
      Pane         : Pane_Slot := Not_In_Pane;
      --  Whether To_Text omits the line while the value equals the record
      --  default, keeping untouched files minimal.
      Omit_Default : Boolean := False;
      --  The detail column a per-column setting refers to; unused otherwise.
      Column       : Files.Preference_Types.Optional_Detail_Column := Files.Preference_Types.Modified_Column;
   end record;

   Scalar_Table : constant array (Scalar_Setting) of Scalar_Descriptor :=
     [Default_View_Mode_Setting =>
        (Key => +"default_view_mode", Error_Key => +"error.settings.invalid_view_mode",
         Pane => Pane_Required, others => <>),
      Show_Hidden_Files_Setting =>
        (Key => +"show_hidden_files", Error_Key => +"error.settings.invalid_boolean",
         Pane => Pane_Required, others => <>),
      Show_File_Extensions_Setting =>
        (Key => +"show_file_extensions", Error_Key => +"error.settings.invalid_boolean",
         Pane => Pane_Required, others => <>),
      Show_Used_Space_Setting =>
        (Key => +"show_used_space", Error_Key => +"error.settings.invalid_boolean",
         Pane => Pane_Required, others => <>),
      Show_Space_Bar_Setting =>
        (Key => +"show_space_bar", Error_Key => +"error.settings.invalid_boolean",
         Pane => Pane_Required, others => <>),
      Show_Item_Totals_Setting =>
        (Key => +"show_item_totals", Error_Key => +"error.settings.invalid_boolean",
         Omit_Default => True, others => <>),
      Sort_Field_Setting =>
        (Key => +"sort_field", Error_Key => +"error.settings.invalid_sort_field",
         Pane => Pane_Required, others => <>),
      Sort_Ascending_Setting =>
        (Key => +"sort_ascending", Error_Key => +"error.settings.invalid_boolean",
         Pane => Pane_Required, others => <>),
      Theme_Setting =>
        (Key => +"theme", Error_Key => +"error.settings.invalid_theme",
         Pane => Pane_Required, others => <>),
      Syntax_Theme_Setting =>
        (Key => +"syntax_theme", Error_Key => +"error.settings.invalid_syntax_theme",
         Pane => Pane_Optional, Omit_Default => True, others => <>),
      Icon_Theme_Setting =>
        (Key => +"icon_theme", Error_Key => +"error.settings.invalid_icon_theme",
         Quoted => True, Pane => Pane_Required, others => <>),
      Font_Choice_Setting =>
        (Key => +"font", Quoted => True, Pane => Pane_Optional, Omit_Default => True, others => <>),
      Font_Pixel_Size_Setting =>
        (Key => +"font_pixel_size", Error_Key => +"error.settings.invalid_font_pixel_size",
         Pane => Pane_Required, others => <>),
      Info_Pane_Open_Setting =>
        (Key => +"info_pane_open", Error_Key => +"error.settings.invalid_boolean",
         others => <>),
      Use_System_Default_Opener_Setting =>
        (Key => +"use_system_default_opener", Error_Key => +"error.settings.invalid_boolean",
         Pane => Pane_Optional, others => <>),
      Check_Copies_Setting =>
        (Key => +"check_copies", Error_Key => +"error.settings.invalid_boolean",
         Pane => Pane_Optional, others => <>),
      Trash_Days_Setting =>
        (Key => +"trash_days", Error_Key => +"error.settings.invalid_trash_days",
         Pane => Pane_Optional, Omit_Default => True, others => <>),
      Group_By_Setting =>
        (Key => +"group_by", Error_Key => +"error.settings.invalid_group",
         Pane => Pane_Optional, others => <>),
      Detail_Column_Order_Setting =>
        (Key => +"detail_column_order", Error_Key => +"error.settings.invalid_column_order",
         Omit_Default => True, others => <>),
      Detail_Column_Modified_Setting =>
        (Key => +"detail_column_modified", Error_Key => +"error.settings.invalid_boolean",
         Pane => Pane_Optional, Column => Files.Preference_Types.Modified_Column, others => <>),
      Detail_Column_Width_Modified_Setting =>
        (Key => +"detail_column_width_modified", Error_Key => +"",
         Omit_Default => True, Column => Files.Preference_Types.Modified_Column, others => <>),
      Detail_Column_Size_Setting =>
        (Key => +"detail_column_size", Error_Key => +"error.settings.invalid_boolean",
         Pane => Pane_Optional, Column => Files.Preference_Types.Size_Column, others => <>),
      Detail_Column_Width_Size_Setting =>
        (Key => +"detail_column_width_size", Error_Key => +"",
         Omit_Default => True, Column => Files.Preference_Types.Size_Column, others => <>),
      Detail_Column_Filetype_Setting =>
        (Key => +"detail_column_filetype", Error_Key => +"error.settings.invalid_boolean",
         Pane => Pane_Optional, Column => Files.Preference_Types.Filetype_Column, others => <>),
      Detail_Column_Width_Filetype_Setting =>
        (Key => +"detail_column_width_filetype", Error_Key => +"",
         Omit_Default => True, Column => Files.Preference_Types.Filetype_Column, others => <>),
      Detail_Column_Created_Setting =>
        (Key => +"detail_column_created", Error_Key => +"error.settings.invalid_boolean",
         Pane => Pane_Optional, Column => Files.Preference_Types.Created_Column, others => <>),
      Detail_Column_Width_Created_Setting =>
        (Key => +"detail_column_width_created", Error_Key => +"",
         Omit_Default => True, Column => Files.Preference_Types.Created_Column, others => <>),
      Detail_Column_Permissions_Setting =>
        (Key => +"detail_column_permissions", Error_Key => +"error.settings.invalid_boolean",
         Pane => Pane_Optional, Column => Files.Preference_Types.Permissions_Column, others => <>),
      Detail_Column_Width_Permissions_Setting =>
        (Key => +"detail_column_width_permissions", Error_Key => +"",
         Omit_Default => True, Column => Files.Preference_Types.Permissions_Column, others => <>),
      Detail_Column_Dimensions_Setting =>
        (Key => +"detail_column_dimensions", Error_Key => +"error.settings.invalid_boolean",
         Pane => Pane_Optional, Column => Files.Preference_Types.Dimensions_Column, others => <>),
      Detail_Column_Width_Dimensions_Setting =>
        (Key => +"detail_column_width_dimensions", Error_Key => +"",
         Omit_Default => True, Column => Files.Preference_Types.Dimensions_Column, others => <>),
      Detail_Column_Length_Setting =>
        (Key => +"detail_column_length", Error_Key => +"error.settings.invalid_boolean",
         Pane => Pane_Optional, Column => Files.Preference_Types.Length_Column, others => <>),
      Detail_Column_Width_Length_Setting =>
        (Key => +"detail_column_width_length", Error_Key => +"",
         Omit_Default => True, Column => Files.Preference_Types.Length_Column, others => <>),
      Detail_Column_Artist_Setting =>
        (Key => +"detail_column_artist", Error_Key => +"error.settings.invalid_boolean",
         Pane => Pane_Optional, Column => Files.Preference_Types.Artist_Column, others => <>),
      Detail_Column_Width_Artist_Setting =>
        (Key => +"detail_column_width_artist", Error_Key => +"",
         Omit_Default => True, Column => Files.Preference_Types.Artist_Column, others => <>),
      Detail_Column_Taken_Setting =>
        (Key => +"detail_column_taken", Error_Key => +"error.settings.invalid_boolean",
         Pane => Pane_Optional, Column => Files.Preference_Types.Taken_Column, others => <>),
      Detail_Column_Width_Taken_Setting =>
        (Key => +"detail_column_width_taken", Error_Key => +"",
         Omit_Default => True, Column => Files.Preference_Types.Taken_Column, others => <>),
      Icon_Zoom_Small_Icons_Setting =>
        (Key => +"icon_zoom_small_icons", Error_Key => +"", Omit_Default => True, others => <>),
      Icon_Zoom_Large_Icons_Setting =>
        (Key => +"icon_zoom_large_icons", Error_Key => +"", Omit_Default => True, others => <>),
      Icon_Zoom_Details_Setting =>
        (Key => +"icon_zoom_details", Error_Key => +"", Omit_Default => True, others => <>),
      Window_Width_Setting =>
        (Key => +"window_width", Error_Key => +"", Omit_Default => True, others => <>),
      Window_Height_Setting =>
        (Key => +"window_height", Error_Key => +"", Omit_Default => True, others => <>)];

   function Scalar_Key (Setting : Scalar_Setting) return String is
     (Scalar_Table (Setting).Key.all);

   function Pane_Slot_Of (Setting : Scalar_Setting) return Pane_Slot is
     (Scalar_Table (Setting).Pane);

   function Is_Pane_Setting (Setting : Scalar_Setting) return Boolean is
     (Scalar_Table (Setting).Pane /= Not_In_Pane);

   --  The diagnostic key Set_Scalar reports for a rejected value of Setting.
   function Scalar_Error_Key (Setting : Scalar_Setting) return String is
     (Scalar_Table (Setting).Error_Key.all);

   --  Find the scalar setting whose key is Key (already lower-cased).
   function Scalar_For_Key
     (Key     : String;
      Setting : out Scalar_Setting)
      return Boolean is
   begin
      for Candidate in Scalar_Setting loop
         if Scalar_Table (Candidate).Key.all = Key then
            Setting := Candidate;
            return True;
         end if;
      end loop;
      Setting := Scalar_Setting'First;
      return False;
   end Scalar_For_Key;

   --  Return the stable on-disk token for a color label.
   function Color_Label_Name (Value : Files.Preference_Types.Color_Label) return String is
   begin
      case Value is
         when Files.Preference_Types.No_Label => return "none";
         when Files.Preference_Types.Red      => return "red";
         when Files.Preference_Types.Orange   => return "orange";
         when Files.Preference_Types.Yellow   => return "yellow";
         when Files.Preference_Types.Green    => return "green";
         when Files.Preference_Types.Blue     => return "blue";
         when Files.Preference_Types.Purple   => return "purple";
         when Files.Preference_Types.Gray     => return "gray";
      end case;
   end Color_Label_Name;

   --  Parse a color-label token into Label. Returns False for an unknown token
   --  (leaving Label unchanged) so the caller can skip the invalid entry.
   function Color_Label_From_Name
     (Text  : String;
      Label : out Files.Preference_Types.Color_Label)
      return Boolean
 is separate;

   function Trim (Text : String) return String renames Files.Text_Basics.Trim_Blanks;

   function Starts_With (Text : String; Prefix : String) return Boolean renames Files.Text_Basics.Starts_With;

   function Contains_Line_Break (Text : String) return Boolean is separate;

   function Mapping_Key_Is_Valid (Text : String) return Boolean is
   begin
      return Text /= ""
        and then Files.Path_Checks.Nul_Free (Text)
        and then not Contains_Line_Break (Text)
        and then Ada.Strings.Fixed.Index (Text, "=") = 0;
   end Mapping_Key_Is_Valid;

   function Mapping_Value_Is_Valid (Text : String) return Boolean is
   begin
      --  Reject whitespace-only values: Add_*_Mapping trims before inserting,
      --  so a value like "   " would pass parse validation yet be dropped on
      --  insert. Validating the trimmed form keeps parse and insert in sync.
      return Trim (Text) /= ""
        and then Files.Path_Checks.Nul_Free (Text)
        and then not Contains_Line_Break (Text);
   end Mapping_Value_Is_Valid;

   function Strip_Quotes (Text : String) return String is separate;

   function Quoted_Value_Is_Valid (Text : String) return Boolean is separate;

   function Next_Action_Token
     (Text  : String;
      Start : Positive;
      Last  : out Natural;
      Found : out Boolean;
      Valid : out Boolean)
      return String
 is separate;

   function Parse_Action (Text : String) return Open_Action is separate;

   function Default_Settings return Settings_Model is separate;

   --  Return the stable settings-file key suffix for a toggleable detail column.
   --  The suffix is a bare identifier (no spaces) so that assembling a settings
   --  key with " = " never yields a user-text literal (see check_all).
   function Detail_Column_Key (Column : Files.Preference_Types.Optional_Detail_Column) return String is
   begin
      case Column is
         when Files.Preference_Types.Modified_Column =>
            return "modified";
         when Files.Preference_Types.Size_Column =>
            return "size";
         when Files.Preference_Types.Filetype_Column =>
            return "filetype";
         when Files.Preference_Types.Created_Column =>
            return "created";
         when Files.Preference_Types.Permissions_Column =>
            return "permissions";
         when Files.Preference_Types.Dimensions_Column =>
            return "dimensions";
         when Files.Preference_Types.Length_Column =>
            return "length";
         when Files.Preference_Types.Artist_Column =>
            return "artist";
         when Files.Preference_Types.Taken_Column =>
            return "taken";
      end case;
   end Detail_Column_Key;

   --  Return the toggleable column named by Suffix, if any.
   function Detail_Column_For_Key
     (Suffix : String;
      Column : out Files.Preference_Types.Optional_Detail_Column)
      return Boolean is
   begin
      for Candidate in Files.Preference_Types.Optional_Detail_Column loop
         if Detail_Column_Key (Candidate) = Suffix then
            Column := Candidate;
            return True;
         end if;
      end loop;
      return False;
   end Detail_Column_For_Key;

   --  Return the settings-file token for a detail column in the column-order
   --  list. The optional columns reuse their stable visibility/width suffix; the
   --  mandatory name column is written as "name".
   function Detail_Column_Order_Token (Column : Files.Preference_Types.Detail_Column) return String is
      use type Files.Preference_Types.Detail_Column;
   begin
      if Column = Files.Preference_Types.Name_Column then
         return "name";
      else
         return Detail_Column_Key (Column);
      end if;
   end Detail_Column_Order_Token;

   --  Resolve a column-order token (name or an optional-column suffix) to its
   --  detail column. Accepts "type" as an alias for the filetype column.
   function Detail_Column_For_Order_Token
     (Token  : String;
      Column : out Files.Preference_Types.Detail_Column)
      return Boolean
   is
      Optional : Files.Preference_Types.Optional_Detail_Column;
   begin
      if Token = "name" then
         Column := Files.Preference_Types.Name_Column;
         return True;
      elsif Token = "type" then
         Column := Files.Preference_Types.Filetype_Column;
         return True;
      elsif Detail_Column_For_Key (Token, Optional) then
         Column := Optional;
         return True;
      else
         return False;
      end if;
   end Detail_Column_For_Order_Token;

   --  Parse a comma-separated column-order value into a permutation with name
   --  pinned first. Returns False when any token is unknown, duplicated, or the
   --  list is not a full permutation of the known columns.
   function Parse_Detail_Column_Order
     (Value : String;
      Order : out Files.Preference_Types.Detail_Column_Order)
      return Boolean
 is separate;

   function Group_Mode_Name (Value : Files.Preference_Types.Group_Mode) return String is
   begin
      case Value is
         when Files.Preference_Types.No_Grouping =>
            return "none";
         when Files.Preference_Types.Group_By_Type =>
            return "type";
         when Files.Preference_Types.Group_By_Modified =>
            return "modified";
         when Files.Preference_Types.Group_By_Size =>
            return "size";
         when Files.Preference_Types.Group_By_Label =>
            return "label";
      end case;
   end Group_Mode_Name;

   function Toggle_Column
     (Settings : Settings_Model;
      Column   : Files.Preference_Types.Detail_Column)
      return Settings_Model
   is
      use type Files.Preference_Types.Detail_Column;
      Result : Settings_Model := Settings;
   begin
      if Column /= Files.Preference_Types.Name_Column then
         Result.Column_Visible (Column) := not Result.Column_Visible (Column);
      end if;
      return Result;
   end Toggle_Column;

   function With_Column_Width
     (Settings : Settings_Model;
      Column   : Files.Preference_Types.Detail_Column;
      Width    : Natural)
      return Settings_Model
   is
      Result : Settings_Model := Settings;
   begin
      if Width = 0 then
         Result.Column_Widths (Column) := 0;
      else
         Result.Column_Widths (Column) :=
           Natural'Max (Width, Files.Preference_Types.Minimum_Detail_Column_Width);
      end if;
      return Result;
   end With_Column_Width;

   function With_Column_Order
     (Settings : Settings_Model;
      Column   : Files.Preference_Types.Detail_Column;
      To_Index : Files.Preference_Types.Detail_Column_Index)
      return Settings_Model
   is
      Result : Settings_Model := Settings;
   begin
      Result.Column_Order :=
        Files.Preference_Types.Move_Column (Settings.Column_Order, Column, To_Index);
      return Result;
   end With_Column_Order;

   function Cycle_Group_By
     (Settings : Settings_Model)
      return Settings_Model
   is
      use type Files.Preference_Types.Group_Mode;
      Result : Settings_Model := Settings;
   begin
      if Settings.Group_By = Files.Preference_Types.Group_Mode'Last then
         Result.Group_By := Files.Preference_Types.Group_Mode'First;
      else
         Result.Group_By := Files.Preference_Types.Group_Mode'Succ (Settings.Group_By);
      end if;
      return Result;
   end Cycle_Group_By;

   function Cycle_Theme
     (Settings : Settings_Model)
      return Settings_Model
   is
      Result : Settings_Model := Settings;
   begin
      Result.Theme :=
        (if Settings.Theme = Theme_Choice'Last then Theme_Choice'First else Theme_Choice'Succ (Settings.Theme));
      return Result;
   end Cycle_Theme;

   function Loadable (Settings : Settings_Model) return Boolean is
     (Parse (To_Text (Settings)).Success);

   function Action_Text_Is_Serializable
     (Action : Open_Action)
      return Boolean is
   begin
      if not Files.Path_Checks.Nul_Free (To_String (Action.Executable))
        or else Contains_Line_Break (To_String (Action.Executable))
      then
         return False;
      end if;

      for Argument of Action.Arguments loop
         if not Files.Path_Checks.Nul_Free (To_String (Argument))
           or else Contains_Line_Break (To_String (Argument))
         then
            return False;
         end if;
      end loop;

      return True;
   end Action_Text_Is_Serializable;

   procedure Add_Extension_Mapping
     (Settings  : in out Settings_Model;
      Extension : String;
      Filetype  : String)
   is
      Key : constant String := Files.File_Types.Normalize_Extension (Extension);
      Value : constant String := Trim (Filetype);
   begin
      if not Mapping_Key_Is_Valid (Key) or else not Mapping_Value_Is_Valid (Value) then
         return;
      end if;

      if Settings.Extension_Filetypes.Contains (Key) then
         Settings.Extension_Filetypes.Replace (Key, Value);
      else
         Settings.Extension_Filetypes.Insert (Key, Value);
      end if;
   end Add_Extension_Mapping;

   procedure Add_Icon_Mapping
     (Settings : in out Settings_Model;
      Filetype : String;
      Icon     : String) is
      Key : constant String := Trim (Filetype);
      Value : constant String := Trim (Icon);
   begin
      if not Mapping_Key_Is_Valid (Key) or else not Mapping_Value_Is_Valid (Value) then
         return;
      end if;

      if Settings.Icon_Mappings.Contains (Key) then
         Settings.Icon_Mappings.Replace (Key, Value);
      else
         Settings.Icon_Mappings.Insert (Key, Value);
      end if;
   end Add_Icon_Mapping;

   procedure Add_Open_Action
     (Settings : in out Settings_Model;
      Token    : String;
      Action   : Open_Action)
 is separate;

   --  Parse a boolean setting value. Target is set on "true"/"false"; Valid is
   --  False for anything else (callers turn that into error.settings.invalid_boolean).
   --  Callers that accept mixed case pass a lower-cased value.
   procedure Parse_Boolean
     (Literal : String;
      Target  : in out Boolean;
      Valid   : out Boolean) is
   begin
      Valid := True;
      if Literal = "true" then
         Target := True;
      elsif Literal = "false" then
         Target := False;
      else
         Valid := False;
      end if;
   end Parse_Boolean;

   function Parse
     (Text : String)
      return Settings_Parse_Result
 is separate;

   function Default_Settings_Text return String is
   begin
      return To_Text (Default_Settings);
   end Default_Settings_Text;

   function View_Mode_Name (Mode : Files.Preference_Types.View_Mode) return String is
   begin
      case Mode is
         when Files.Preference_Types.Small_Icons =>
            return "small_icons";
         when Files.Preference_Types.Large_Icons =>
            return "large_icons";
         when Files.Preference_Types.Details =>
            return "details";
      end case;
   end View_Mode_Name;

   function Sort_Field_Name (Field : Files.Types.Sort_Field) return String is
   begin
      case Field is
         when Files.Types.Sort_Name =>
            return "name";
         when Files.Types.Sort_Type =>
            return "filetype";
         when Files.Types.Sort_Size =>
            return "size";
         when Files.Types.Sort_Created =>
            return "created";
         when Files.Types.Sort_Changed =>
            return "modified";
         when Files.Types.Sort_Kind =>
            return "kind";
         when Files.Types.Sort_Length =>
            return "length";
         when Files.Types.Sort_Artist =>
            return "artist";
         when Files.Types.Sort_Dimensions =>
            return "dimensions";
         when Files.Types.Sort_Taken =>
            return "taken";
      end case;
   end Sort_Field_Name;

   function Boolean_Name (Value : Boolean) return String is
   begin
      return (if Value then "true" else "false");
   end Boolean_Name;

   function Theme_Name (Value : Theme_Choice) return String is
   begin
      case Value is
         when Theme_Dark =>
            return "dark";
         when Theme_Light =>
            return "light";
         when Theme_High_Contrast =>
            return "high_contrast";
      end case;
   end Theme_Name;

   function Syntax_Theme_Name (Value : Syntax_Theme_Choice) return String is
     (case Value is
         when Same_As_Theme   => "same",
         when Solarized_Dark  => "solarized_dark",
         when Solarized_Light => "solarized_light",
         when Monokai         => "monokai",
         when Github_Dark     => "github_dark",
         when Github_Light    => "github_light");

   function Action_Token_Text (Value : String) return String is separate;

   function Scalar_Text
     (Settings : Settings_Model;
      Setting  : Scalar_Setting)
      return String
 is separate;

   procedure Set_Scalar
     (Settings  : in out Settings_Model;
      Setting   : Scalar_Setting;
      Text      : String;
      Error_Key : out UString)
 is separate;

   --  One [settings] line for Setting holding the unquoted value Value.
   function Scalar_Line (Setting : Scalar_Setting; Value : String) return String is
     (Scalar_Key (Setting) & " = "
      & (if Scalar_Table (Setting).Quoted then Action_Token_Text (Value) else Value));

   function Action_Text (Action : Open_Action) return String is
      Result : Unbounded_String := Null_Unbounded_String;
   begin
      if Action.Use_Shell then
         Append (Result, "shell:");
      end if;

      Append (Result, Action_Token_Text (To_String (Action.Executable)));
      for Argument of Action.Arguments loop
         Append (Result, " ");
         Append (Result, Action_Token_Text (To_String (Argument)));
      end loop;

      return To_String (Result);
   end Action_Text;

   function Saved_Search_Is_Valid (Item : Saved_Search) return Boolean is
      function Storable (Text : UString) return Boolean is
        (Files.Path_Checks.Nul_Free (To_String (Text)) and then not Contains_Line_Break (To_String (Text)));
   begin
      return Trim (To_String (Item.Name)) /= ""
        and then Length (Item.Folder) > 0
        and then Storable (Item.Name)
        and then Storable (Item.Folder)
        and then Storable (Item.Words);
   end Saved_Search_Is_Valid;

   function Note_Is_Valid (Text : String) return Boolean is
     (Text'Length <= Max_Note_Bytes and then Persistent_Path_Is_Valid (Text));

   function Headed_Text (Head, Tail : String) return String is
      Result : Unbounded_String;
   begin
      for Letter of Head loop
         case Letter is
            when '%'    => Append (Result, "%25");
            when '|'    => Append (Result, "%7C");
            when others => Append (Result, Letter);
         end case;
      end loop;
      return To_String (Result) & "|" & Tail;
   end Headed_Text;

   function Read_Headed (Text : String; Head, Tail : out UString) return Boolean is
      Bar   : constant Natural := Ada.Strings.Fixed.Index (Text, "|");
      Index : Positive := Text'First;
   begin
      Head := Null_Unbounded_String;
      Tail := Null_Unbounded_String;
      if Bar <= Text'First or else Bar = Text'Last then
         return False;
      end if;
      while Index < Bar loop
         if Index + 2 < Bar and then Text (Index .. Index + 2) in "%25" | "%7C" then
            Append (Head, (if Text (Index + 1) = '2' then '%' else '|'));
            Index := Index + 3;
         else
            Append (Head, Text (Index));
            Index := Index + 1;
         end if;
      end loop;
      Tail := To_Unbounded_String (Text (Bar + 1 .. Text'Last));
      return True;
   end Read_Headed;

   function Search_Text (Item : Saved_Search) return String is separate;

   function Read_Search (Text : String; Item : out Saved_Search) return Boolean is separate;

   procedure Sort (Keys : in out String_Vectors.Vector) is
      function Less (Left : UString; Right : UString) return Boolean is
      begin
         return To_String (Left) < To_String (Right);
      end Less;

      package Sorting is new String_Vectors.Generic_Sorting ("<" => Less);
   begin
      Sorting.Sort (Keys);
   end Sort;

   function To_Text
     (Settings : Settings_Model)
      return String
 is separate;

   function Command_Rebound
     (Before, After : Shortcut_Override_Vectors.Vector;
      Command       : UString)
      return Boolean
   is
      use type Shortcut_Override_Vectors.Vector;

      --  The overrides Overrides holds for Command, in their order.
      function Entries_Of (Overrides : Shortcut_Override_Vectors.Vector) return Shortcut_Override_Vectors.Vector is
         Found : Shortcut_Override_Vectors.Vector;
      begin
         for Override of Overrides loop
            if Override.Command = Command then
               Found.Append (Override);
            end if;
         end loop;
         return Found;
      end Entries_Of;
   begin
      return Entries_Of (Before) /= Entries_Of (After);
   end Command_Rebound;

end Files.Settings;
