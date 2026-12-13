with Ada.Text_IO;

with Files_Icons;

--  Draw Files' icon into the .ico and .icns committed beside it.
--  Run from the repository root after changing the drawing; release_check
--  fails while they differ from what it gives.
procedure Make_Icons is
begin
   Files_Icons.Write (Files_Icons.Windows_File, Files_Icons.Windows_Icon ("."));
   Ada.Text_IO.Put_Line ("wrote " & Files_Icons.Windows_File);
   Files_Icons.Write (Files_Icons.Mac_File, Files_Icons.Mac_Icon ("."));
   Ada.Text_IO.Put_Line ("wrote " & Files_Icons.Mac_File);
end Make_Icons;
