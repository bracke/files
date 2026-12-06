--  Where the files project is, for the tools that run from its root or its
--  tools folder (check_all, release_check).
package Tool_Paths is

   --  @return The project root: the current folder when it holds files.gpr,
   --    its parent when that does, else the current folder.
   function Project_Root return String;

end Tool_Paths;
