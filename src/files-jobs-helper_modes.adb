with Ada.Strings.Unbounded;
with Files.IO.Fs_Primitives;
with Hostkit.Fs;

package body Files.Jobs.Helper_Modes is
   use type Hostkit.Spawn.Spawn_Outcome;

   function Mode_Of (Argument : String; Found : out Boolean) return Helper_Mode is
   begin
      for Mode in Helper_Mode loop
         if Argument = Flag (Mode) then
            Found := True;
            return Mode;
         end if;
      end loop;
      Found := False;
      return Helper_Mode'First;
   end Mode_Of;

   function Companion_Program (Mode_Flag, Own_Executable, Own_Program : String) return String is
   begin
      if Mode_Flag /= Flag (Watch) or else Own_Executable = "" or else Own_Program /= Own_Executable then
         return "";
      end if;
      declare
         Beside : constant String :=
           Hostkit.Fs.Join
             (Files.IO.Fs_Primitives.Parent_Directory (Own_Executable), "files-watch" & Hostkit.Fs.Executable_Suffix);
      begin
         return (if Hostkit.Fs.Is_Executable (Beside) then Beside else "");
      end;
   end Companion_Program;

   function Start_Helper
     (Arguments : Files.Types.String_Vectors.Vector;
      Child     : out Hostkit.Spawn.Process_Handle;
      Program   : String := "") return Boolean is
      function Started (With_Program : String) return Boolean is
        (Hostkit.Spawn.Start (With_Program, Arguments, (others => <>), Child) = Hostkit.Spawn.Spawn_Ok);

      Companion : constant String :=
        (if Program /= "" or else Arguments.Is_Empty then ""
         else Companion_Program
                (Ada.Strings.Unbounded.To_String (Arguments.First_Element),
                 Hostkit.Fs.Own_Executable, Hostkit.Fs.Own_Program));
   begin
      return (Companion /= "" and then Started (Companion))
        or else Started (if Program = "" then Hostkit.Fs.Own_Program else Program);
   end Start_Helper;

end Files.Jobs.Helper_Modes;
