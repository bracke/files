with Files.Leaf_Names;
separate (Files.File_System)
function First_Free_Leaf
  (Directory : String;
   Base      : String;
   Extension : String;
   Marker    : not null access function (Attempt : Natural) return String;
   First     : Natural := 1)
   return String
is
   --  Asked once: the search may try thousands of names.
   Limit : constant Hostkit.Fs.Leaf_Name_Limit := Name_Rules_Of (Directory).Name_Limit;

   --  A name the host will not answer for raises (Is_Taken): never
   --  handed out as free.
   function Taken (Leaf : String) return Boolean is
     (Files.IO.Fs_Primitives.Is_Taken (Hostkit.Fs.Join (Directory, Leaf)));

   Free : constant String :=
     Files.Leaf_Names.First_Free (Base, Extension, Marker, Taken'Access, Limit, First);
begin
   if Free = "" then
      raise Ada.Directories.Use_Error with "no_free_name=" & Directory;
   end if;
   return Free;
end First_Free_Leaf;
