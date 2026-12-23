with Files.Controller;
with Files.Fonts;
with Files.Model.Settings_Pane;
with Files.Overlays.Settings_Form;
with Files.Overlays.Settings_Form.Testing;
with Files.Settings.Drafts;
with Guikit.Fonts;
separate (Files_Suite.Settings)
   procedure Test_Settings_Font_Choice (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      package SP renames Guikit.Settings_Panel;

      Families : constant Guikit.Fonts.Font_Family_Vectors.Vector := Files.Fonts.Monospace_Families;

      --  The Font field the form builds from Draft.
      function Font_Field (Draft : Files.Settings.Settings_Draft) return SP.Field is
      begin
         for Field of Files.Overlays.Settings_Form.Testing.Fields (Draft) loop
            if To_String (Field.Key) = "settings.font" then
               return Field;
            end if;
         end loop;
         Assert (False, "the form has a Font field");
         return (others => <>);
      end Font_Field;

      Draft : Files.Settings.Settings_Draft := Files.Settings.Drafts.Make_Draft (Files.Settings.Default_Settings);
      Field : SP.Field := Font_Field (Draft);
   begin
      Assert (SP."=" (Field.Kind, SP.Dropdown), "the font is a dropdown");
      Assert (Length (Field.Value) = 0, "the default font is automatic");
      Assert (Natural (Field.Option_Values.Length) = Natural (Families.Length) + 1,
              "Automatic and each installed monospaced family are offered");
      Assert (Length (Field.Option_Values.First_Element) = 0, "Automatic comes first, as no font");
      for Index in Families.First_Index .. Families.Last_Index loop
         Assert (Field.Option_Values (Index + 1) = Families (Index).Path
                 and then Field.Option_Labels (Index + 1) = Families (Index).Name,
                 "a family is offered by name, with its file as the value");
      end loop;

      --  A chosen font no longer installed stays offered, by its file name.
      Draft.Scalars (Files.Settings.Font_Choice_Setting) := To_Unbounded_String ("/gone/Old Mono.ttf");
      Field := Font_Field (Draft);
      Assert (Field.Option_Values.Last_Element = To_Unbounded_String ("/gone/Old Mono.ttf")
              and then Field.Option_Labels.Last_Element = To_Unbounded_String ("Old Mono.ttf"),
              "a chosen font that is gone is offered by its file name");
      Files_Suite.Support.Assert_Equal
        (Files.Fonts.Font_Path_For ("/gone/Old Mono.ttf"), Files.Fonts.Font_Path_For (""),
         "a font that is gone is drawn with the default");
      if not Families.Is_Empty then
         Files_Suite.Support.Assert_Equal
           (Files.Fonts.Font_Path_For (To_String (Families.First_Element.Path)),
            To_String (Families.First_Element.Path), "a chosen installed font is drawn with");
      end if;

      --  The settings window draws in the draft's font while it is open,
      --  a preview of each font stepped to; other windows in the saved one.
      declare
         Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
         Window   : Files.Model.Window_Model;
         Browser  : Files.Model.Window_Model;
         Saved    : constant Unbounded_String := To_Unbounded_String ("/fonts/Saved Mono.ttf");
      begin
         Settings.Font_Path := Saved;
         Files.Controller.Open_Settings_Window (Window, Settings, Root);
         Draft := Files.Model.Settings_Pane.Draft_Of (Window);
         Assert (Files.Model.Settings_Pane.Shown_Font (Window, Saved) = Saved,
                 "the settings window opens in the saved font");
         Draft.Scalars (Files.Settings.Font_Choice_Setting) := To_Unbounded_String ("/fonts/Stepped Mono.ttf");
         Files.Overlays.Settings_Form.Set_Draft (Window, Draft);
         Assert (Files.Model.Settings_Pane.Shown_Font (Window, Saved) = To_Unbounded_String ("/fonts/Stepped Mono.ttf"),
                 "the settings window shows the font stepped to before it is saved");
         Assert (Files.Model.Settings_Pane.Shown_Font (Browser, Saved) = Saved,
                 "a browser window keeps the saved font");
      end;
   end Test_Settings_Font_Choice;
