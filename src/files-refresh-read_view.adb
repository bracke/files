separate (Files.Refresh)
function Read_View
  (Root     : String;
   Query    : String;
   Searched : Files.UI_Types.Search_Scope;
   Recent   : Boolean;
   Settings : Files.Settings.Settings_Model;
   Previous : Files.File_System_Types.Directory_Signature;
   Folder   : Folder_Read;
   Force    : Boolean := True)
   return View_Read
is
   use type Files.UI_Types.Search_Scope;
   Classes : constant Files.File_Types.Classification := Files.Settings.Classification_Of (Settings);
   Options : constant Files.Types.Listing_Options := Files.Settings.Listing_Options_Of (Settings);
   Read    : View_Read;
begin
   Read.Signature := Previous;
   if Recent then
      --  The Recent view has no folder: it is rebuilt from the recent paths.
      Read.Items := Load_Recent_Items (Settings);
      Read.Success := True;
      Read.Reloaded := True;
   elsif Searched /= Files.UI_Types.Filter_Here then
      --  Search results have no listing to read: the search runs again, so
      --  what changed shows among them and they stay shown.
      declare
         Found : constant Files.File_System.Search.Folder_Search_Result :=
           Search_View (Root, Query, Searched, Settings);
      begin
         Read.Success := Found.Success;
         Read.Reloaded := Found.Success;
         Read.Error_Key := Found.Error_Key;
         if Found.Success then
            Read.Items := Found.Items;
            Read.Notice := Found.Notice;
            Read.Looked_At := Found.Looked_At;
            Read.Signature := Found.Signature;
         end if;
      end;
   else
      case Folder is
         when Load_Deferring_Thumbnails =>
            declare
               Load : constant Files.File_System.Directory_Load_Result :=
                 Files.File_System.Load_Directory_Deferring_Thumbnails (Root, Classes, Options);
            begin
               Read.Success := Load.Success;
               Read.Reloaded := Load.Success;
               Read.Error_Key := Load.Error_Key;
               if Load.Success then
                  Read.Items := Load.Items;
                  Read.Signature := Load.Signature;
               end if;
            end;
         when Load_If_Changed_Deferring_Thumbnails | Load_If_Changed_Generating_Thumbnails =>
            declare
               Change : constant Files.File_System.Directory_Change_Result :=
                 Files.File_System.Detect_Directory_Change (Previous, Root);
            begin
               --  Unchanged, it still leaves out the entries it did.
               Read.Signature := (Change.After_State with delta Left_Out => Previous.Left_Out);
               Read.Error_Key := Change.Error_Key;
               if Length (Change.Error_Key) = 0 then
                  Read.Success := True;
                  if Force or else Change.Changed then
                     declare
                        Loaded : constant Files.File_System.Directory_Load_Result :=
                          (if Folder = Load_If_Changed_Deferring_Thumbnails
                           then Files.File_System.Load_Directory_Deferring_Thumbnails (Root, Classes, Options)
                           else Files.File_System.Load_Directory_Generating_Thumbnails (Root, Classes, Options));
                     begin
                        --  The signature stays the one taken before the
                        --  listing, so a change during it reads again.
                        Read.Success := Loaded.Success;
                        Read.Reloaded := Loaded.Success;
                        Read.Items := Loaded.Items;
                        Read.Signature.Left_Out := Loaded.Signature.Left_Out;
                        Read.Error_Key := Loaded.Error_Key;
                     end;
                  end if;
               end if;
            end;
      end case;
   end if;
   return Read;
end Read_View;
