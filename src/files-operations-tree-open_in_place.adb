with Ada.Strings.Unbounded;
with Files.File_Types;
with Files.Model.Expansion;
with Files.Types;

separate (Files.Operations.Tree)
procedure Open_In_Place
  (Model    : in out Files.Model.Window_Model;
   Settings : Files.Settings.Settings_Model;
   Path     : String)
is
   Classes : constant Files.File_Types.Classification := Files.Settings.Classification_Of (Settings);
   Options : constant Files.Types.Listing_Options := Files.Settings.Listing_Options_Of (Settings);
   Loaded  : constant Files.File_System.Directory_Load_Result :=
     Files.File_System.Load_Directory (Path, Classes, Options);
begin
   if Loaded.Success then
      Files.Model.Expansion.Expand (Model, Path, Loaded.Items, Classes, Options);
   else
      Files.Model.Set_Error (Model, Ada.Strings.Unbounded.To_String (Loaded.Error_Key), Path);
   end if;
end Open_In_Place;
