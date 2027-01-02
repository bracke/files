with Ada.Strings.Unbounded;

with Guikit.Command_Palette;
with Guikit.Row_Form;
with Guikit.Settings_Panel;

with Files.Overlays.Command_Palette;
with Files.Overlays.Regexp_Helper;
with Files.Regexp_Forms;
with Files.Localization;
with Files.Settings;
with Files.Model.Command_Palette;
with Files.Model.Regexp_Helper;
with Files.Model.Settings_Pane;

package body Files.Overlays is

   use Ada.Strings.Unbounded;
   use type Files.Model.Palette_Mode;
   use type Files.Model.Prompt_Kind;

   procedure Build_Palette_Frame
     (Model         : in out Files.Model.Window_Model;
      Region        : Overlay_Region;
      Focused       : Boolean;
      Rectangles    : out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text          : out Guikit.Draw.Text_Command_Vectors.Vector;
      Icons         : out Guikit.Draw.Icon_Command_Vectors.Vector;
      Accessibility : out Guikit.Draw.Accessibility_Node_Vectors.Vector)
   is
      procedure Draw (Palette : in out Guikit.Command_Palette.Palette) is
      begin
         Guikit.Command_Palette.Build_Frame
           (P             => Palette,
            Region_X      => Region.X,
            Region_Y      => Region.Y,
            Region_Width  => Region.Width,
            Region_Height => Region.Height,
            Clip_Width    => Region.Clip_Width,
            Clip_Height   => Region.Clip_Height,
            Focused       => Focused,
            Hover_X       => -1,
            Hover_Y       => -1,
            Rectangles    => Rectangles,
            Text          => Text,
            Icons         => Icons,
            Accessibility => Accessibility);
      end Draw;
   begin
      --  An out vector keeps what it held (it is passed by reference): the
      --  frame replaces the previous one, it is not added to it.
      Rectangles.Clear;
      Text.Clear;
      Icons.Clear;
      Accessibility.Clear;
      --  The commands in the current language, listed here: the model does
      --  not localize.
      Files.Overlays.Command_Palette.Ensure_Listed (Model);
      Files.Model.Command_Palette.With_Panel
        (Model,
         Region.Line_Height,
         Title       =>
           Files.Localization.Text
             (case Files.Model.Command_Palette.Prompt_Of (Model) is
                 when Files.Model.Prompt_Select_Matching => "prompt.select_matching.title",
                 when Files.Model.Prompt_Rename_Many => "prompt.rename_many.title",
                 when Files.Model.Prompt_Connect_Server => "prompt.connect_server.title",
                 when Files.Model.Prompt_Save_Search => "prompt.save_search.title",
                 when Files.Model.Prompt_Rename_Search => "prompt.rename_search.title",
                 when Files.Model.Prompt_Password => "prompt.password.title",
                 when Files.Model.Prompt_Extract_Entry => "prompt.extract_entry.title",
                 when Files.Model.Prompt_Template => "prompt.template.title",
                 when Files.Model.Prompt_New_Password => "prompt.new_password.title",
                 when Files.Model.Prompt_Encrypt => "prompt.encrypt.title",
                 when Files.Model.Prompt_Add_To_Archive => "prompt.add_archive.title",
                 when Files.Model.Prompt_Verify_Checksum => "prompt.verify_checksum.title",
                 when Files.Model.Prompt_Change_Date => "prompt.change_date.title",
                 when Files.Model.Prompt_Resize_Pictures => "prompt.resize.title",
                 when Files.Model.Prompt_Crop_Pictures => "prompt.crop.title",
                 when Files.Model.Prompt_Take_Pages => "prompt.pages.title",
                 when Files.Model.Prompt_Tree_Permissions => "prompt.permissions.title",
                 when Files.Model.Prompt_Erase => "prompt.erase.title",
                 when Files.Model.Prompt_Sound_Field | Files.Model.Prompt_Sound_Value => "prompt.sound.title",
                 when Files.Model.Prompt_Sync_Folders => "prompt.sync.title",
                 when Files.Model.Prompt_Note => "prompt.note.title",
                 when Files.Model.Prompt_Run_Command => "prompt.own.title",
                 when Files.Model.Prompt_Forget_Command => "prompt.own.forget_title",
                 when Files.Model.No_Prompt =>
                   (if Files.Model.Command_Palette.Mode_Of (Model) = Files.Model.Palette_Open_With
                    then "command_palette.title.open_with"
                    else "command_palette.title")),
         Empty_State =>
           Files.Localization.Text
             (if Files.Model.Command_Palette.Prompt_Of (Model) = Files.Model.No_Prompt
              then "command.palette.empty"
              else "prompt.empty"),
         Close_Label => Files.Localization.Text ("command.action.close"),
         Placeholder =>
           (case Files.Model.Command_Palette.Prompt_Of (Model) is
               when Files.Model.Prompt_Select_Matching =>
                 Files.Localization.Text ("prompt.select_matching.placeholder"),
               when Files.Model.Prompt_Rename_Many => Files.Localization.Text ("prompt.rename_many.placeholder"),
               when Files.Model.Prompt_Connect_Server => Files.Localization.Text ("prompt.connect_server.placeholder"),
               when Files.Model.Prompt_Save_Search | Files.Model.Prompt_Rename_Search =>
                 Files.Localization.Text ("prompt.save_search.placeholder"),
               when Files.Model.Prompt_Password | Files.Model.New_Password_Prompt =>
                 Files.Localization.Text ("prompt.password.placeholder"),
               when Files.Model.Prompt_Extract_Entry | Files.Model.Prompt_Add_To_Archive =>
                 Files.Localization.Text ("prompt.extract_entry.placeholder"),
               when Files.Model.Prompt_Note => Files.Localization.Text ("prompt.note.placeholder"),
               when Files.Model.Prompt_Run_Command => Files.Localization.Text ("prompt.own.placeholder"),
               when Files.Model.Prompt_Forget_Command => "",
               when Files.Model.Prompt_Template => Files.Localization.Text ("prompt.template.placeholder"),
               when Files.Model.Prompt_Verify_Checksum =>
                 Files.Localization.Text ("prompt.verify_checksum.placeholder"),
               when Files.Model.Prompt_Change_Date => Files.Localization.Text ("prompt.change_date.placeholder"),
               when Files.Model.Prompt_Resize_Pictures => Files.Localization.Text ("prompt.resize.placeholder"),
               when Files.Model.Prompt_Crop_Pictures => Files.Localization.Text ("prompt.crop.placeholder"),
               when Files.Model.Prompt_Take_Pages => Files.Localization.Text ("prompt.pages.placeholder"),
               when Files.Model.Prompt_Tree_Permissions => Files.Localization.Text ("prompt.permissions.placeholder"),
               when Files.Model.Prompt_Erase | Files.Model.Prompt_Sound_Field | Files.Model.Prompt_Sync_Folders => "",
               when Files.Model.Prompt_Sound_Value =>
                 Files.Localization.Text
                   (Files.Overlays.Command_Palette.Sound_Field_Key
                      (Files.Model.Command_Palette.Asked_Field (Model))),
               when Files.Model.No_Prompt => ""),
         Draw        => Draw'Access);
   end Build_Palette_Frame;

   procedure Build_Settings_Frame
     (Model         : in out Files.Model.Window_Model;
      Region        : Overlay_Region;
      Focused       : Boolean;
      Hover_X       : Integer := -1;
      Hover_Y       : Integer := -1;
      Tooltip_Ready : Boolean := True;
      Rectangles    : out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text          : out Guikit.Draw.Text_Command_Vectors.Vector;
      Accessibility : out Guikit.Draw.Accessibility_Node_Vectors.Vector)
   is
      Config : Guikit.Settings_Panel.Configuration;
      Draft  : constant Files.Settings.Settings_Draft := Files.Model.Settings_Pane.Draft_Of (Model);

      procedure Draw (Panel : in out Guikit.Settings_Panel.Panel) is
      begin
         Guikit.Settings_Panel.Build_Frame
           (P             => Panel,
            Region_X      => Region.X,
            Region_Y      => Region.Y,
            Region_Width  => Region.Width,
            Region_Height => Region.Height,
            Clip_Width    => Region.Clip_Width,
            Clip_Height   => Region.Clip_Height,
            Focused       => Focused,
            Hover_X       => Hover_X,
            Hover_Y       => Hover_Y,
            Rectangles    => Rectangles,
            Text          => Text,
            Accessibility => Accessibility,
            Tooltip_Ready => Tooltip_Ready);
      end Draw;
   begin
      --  An out vector keeps what it held (it is passed by reference): the
      --  frame replaces the previous one, it is not added to it.
      Rectangles.Clear;
      Text.Clear;
      Accessibility.Clear;
      Config.Line_Height := Region.Line_Height;
      Config.Title := To_Unbounded_String (Files.Localization.Text ("settings.title"));
      Config.Switch_Tooltip := To_Unbounded_String (Files.Localization.Text ("settings.tabs.hint"));
      Config.Close_Label := To_Unbounded_String (Files.Localization.Text ("command.action.close"));
      --  The settings' own window titles and closes them.
      Config.Bare := Files.Model.Settings_Pane.Is_Window (Model);
      if Files.Model.Settings_Pane.Is_Capturing (Model) then
         --  While a chord is being captured, the footer prompts for input
         --  instead of showing any pending validation error.
         Config.Status := To_Unbounded_String (Files.Localization.Text ("settings.shortcut.capturing"));
      elsif not Draft.Valid and then Length (Draft.Error_Key) > 0 then
         Config.Status := To_Unbounded_String (Files.Localization.Text (To_String (Draft.Error_Key)));
         Config.Status_Is_Error := True;
      end if;
      Files.Model.Settings_Pane.With_Panel (Model, Config, Draw'Access);
   end Build_Settings_Frame;

   procedure Build_Regexp_Frame
     (Model         : in out Files.Model.Window_Model;
      Region        : Overlay_Region;
      Focused       : Boolean;
      Hover_X       : Integer := -1;
      Hover_Y       : Integer := -1;
      Rectangles    : out Guikit.Draw.Rectangle_Command_Vectors.Vector;
      Text          : out Guikit.Draw.Text_Command_Vectors.Vector;
      Accessibility : out Guikit.Draw.Accessibility_Node_Vectors.Vector)
   is
      procedure Draw (Form : in out Guikit.Row_Form.Form) is
      begin
         Files.Regexp_Forms.Draw
           (Form, Region.X, Region.Y, Region.Width, Region.Height, Region.Clip_Width, Region.Clip_Height,
            Region.Line_Height, Focused, Hover_X, Hover_Y, Rectangles, Text, Accessibility);
      end Draw;
   begin
      Files.Overlays.Regexp_Helper.Ensure_Listed (Model);
      Files.Model.Regexp_Helper.With_Form (Model, Draw'Access);
   end Build_Regexp_Frame;

end Files.Overlays;
