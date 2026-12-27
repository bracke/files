--  Test-only access to which program a helper is started from.
package Files.Jobs.Helper_Modes.Testing is

   --  @param Mode_Flag The flag the helper is started with.
   --  @param Own_Executable The starting program's file.
   --  @param Own_Program What starts that very program again.
   --  @return The mode's own program beside it, or "" for the program itself.
   function Companion_Program (Mode_Flag, Own_Executable, Own_Program : String) return String;

end Files.Jobs.Helper_Modes.Testing;
