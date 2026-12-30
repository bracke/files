with Ada.Strings.Unbounded;
with Hostkit.Process;

package body Files.Application.Homepage is

   Address : constant String := "https://github.com/bracke/files";

   function Open return Boolean is
      Program   : Ada.Strings.Unbounded.Unbounded_String;
      Arguments : Hostkit.String_Vectors.Vector;
   begin
      --  The scheme's type is by what a Linux desktop finds the browser.
      return
        Hostkit.Process.Default_Opener ("x-scheme-handler/https", Address, Program, Arguments)
        and then Hostkit.Process.Launch (Ada.Strings.Unbounded.To_String (Program), Arguments);
   end Open;

end Files.Application.Homepage;
