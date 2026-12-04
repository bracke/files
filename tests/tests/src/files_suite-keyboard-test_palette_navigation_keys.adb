with Files.Model.Command_Palette;
with Files_Suite.Support.Models;
with Guikit.Mirroring;
separate (Files_Suite.Keyboard)
   --  The palette on top takes its navigation keys through the real key
   --  path: Down and Up step the highlight, Home and End jump to the ends,
   --  the page keys page, and Left and Right step it as laid out -- traded in
   --  a mirrored window, as the rest of the frame is.
   procedure Test_Palette_Navigation_Keys (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Model    : Files.Model.Window_Model := Files_Suite.Support.Models.Sample_Model;
      Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Result   : Files.Interaction.Interaction_Result;

      procedure Press (Key : Guikit.Input.Key_Code) is
      begin
         Files.Interaction.Handle_Key
           (Model => Model, Settings => Settings, Settings_Path => "", Key => Key, Result => Result);
      end Press;

      function Highlighted return Natural is (Files.Model.Command_Palette.Selected_Id (Model));
   begin
      Files.Model.Command_Palette.Open (Model);
      Press (Guikit.Input.Key_Home);
      Assert (Files.Model.Command_Palette.Result_Count (Model) >= 3, "the palette lists several commands");
      declare
         First  : constant Natural := Highlighted;
         Second : Natural;
         Last   : Natural;
      begin
         Assert (First /= 0, "Home highlights the first command");
         Press (Guikit.Input.Key_Down);
         Second := Highlighted;
         Assert (Second /= 0 and then Second /= First, "Down steps the highlight to the next command");
         Press (Guikit.Input.Key_Up);
         Files_Suite.Support.Assert_Equal (Highlighted, First, "Up steps it back to the first");
         Press (Guikit.Input.Key_End);
         Last := Highlighted;
         Assert (Last /= 0 and then Last /= First and then Last /= Second, "End highlights the last command");
         Press (Guikit.Input.Key_Home);
         Files_Suite.Support.Assert_Equal (Highlighted, First, "Home goes back to the first");
         Press (Guikit.Input.Key_Page_Down);
         Assert (Highlighted /= First, "Page Down pages the highlight down");
         Press (Guikit.Input.Key_Page_Up);
         Files_Suite.Support.Assert_Equal (Highlighted, First, "Page Up pages it back to the first");

         Press (Guikit.Input.Key_Right);
         Files_Suite.Support.Assert_Equal (Highlighted, Second, "Right steps the highlight on, as Down does");
         Press (Guikit.Input.Key_Left);
         Files_Suite.Support.Assert_Equal (Highlighted, First, "Left steps it back, as Up does");

         --  Mirrored, the rows are laid out the other way round: Left steps
         --  on and Right back.
         Guikit.Mirroring.Set_Mirrored_Layout (True);
         Press (Guikit.Input.Key_Left);
         Files_Suite.Support.Assert_Equal (Highlighted, Second, "mirrored, Left steps the highlight on");
         Press (Guikit.Input.Key_Right);
         Files_Suite.Support.Assert_Equal (Highlighted, First, "mirrored, Right steps it back");
         Guikit.Mirroring.Set_Mirrored_Layout (False);
         Assert (Files.Model.Command_Palette.Is_Open (Model), "the navigation keys leave the palette open");
      end;
   exception
      when others =>
         Guikit.Mirroring.Set_Mirrored_Layout (False);
         raise;
   end Test_Palette_Navigation_Keys;
