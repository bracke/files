separate (Files.Controller)
   procedure Set_Font_Size
     (Model         : in out Files.Model.Window_Model;
      Settings      : in out Files.Settings.Settings_Model;
      Settings_Path : String;
      Size          : Positive;
      Save_Now      : Boolean;
      Accepted      : out Boolean)
   is
      use type Files.Settings.Storage.Commit_Decision;
      Updated : constant Files.Settings.Settings_Model := (Settings with delta Font_Pixel_Size => Size);
   begin
      Accepted := False;
      if Size = Settings.Font_Pixel_Size then
         return;
      end if;
      if Save_Now then
         Commit_Settings (Model, Settings, Updated, Settings_Path, Accepted => Accepted);
      else
         Accepted := Apply_Unsaved (Model, Settings, Updated) = Files.Settings.Storage.Commit_Accepted;
         if Accepted then
            --  Written once the wheel or the held keys rest, as a held
            --  settings step is (Persist_Held_Settings).
            Files.Model.Defer_Held_Save (Model);
         end if;
      end if;
   end Set_Font_Size;
