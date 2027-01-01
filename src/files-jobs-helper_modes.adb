with Ada.Directories;
with Ada.Streams;
with Ada.Strings.Unbounded;
with Files.IO.Fs_Primitives;
with Hostkit.Descriptors;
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
      Program   : String := "";
      Secret    : String := "") return Boolean
   is
      package Descriptors renames Hostkit.Descriptors;
      --  The secret's pipe, while there is one.
      Input, Output : Descriptors.Descriptor := Descriptors.Invalid;

      function Started (With_Program : String) return Boolean is
        (Hostkit.Spawn.Start (With_Program, Arguments, (Input => Input, others => <>), Child)
           = Hostkit.Spawn.Spawn_Ok);

      --  Put the secret, which fits, into a new pipe whose reading end the
      --  child is given.
      function Secret_Is_Ready return Boolean is
         use type Ada.Streams.Stream_Element_Offset;
         use type Descriptors.Transfer_Outcome;
         Ends : Descriptors.Pipe_Ends;
         Data : Ada.Streams.Stream_Element_Array (1 .. Secret'Length);
         Last : Ada.Streams.Stream_Element_Offset;
         Done : Boolean;
      begin
         if not Descriptors.Create_Pipe (Ends) then
            return False;
         end if;
         Input := Ends.Read_End;
         Output := Ends.Write_End;
         for I in Data'Range loop
            Data (I) := Character'Pos (Secret (Secret'First + Integer (I) - 1));
         end loop;
         Done := Descriptors.Write (Output, Data, Last) = Descriptors.Transfer_Ok
           and then Last = Data'Last
           and then Descriptors.Set_Inheritable (Input, True);
         --  Closed before the child starts, so that it reads to an end.
         Descriptors.Close (Output);
         return Done;
      end Secret_Is_Ready;

      Companion : constant String :=
        (if Program /= "" or else Arguments.Is_Empty then ""
         else Companion_Program
                (Ada.Strings.Unbounded.To_String (Arguments.First_Element),
                 Hostkit.Fs.Own_Executable, Hostkit.Fs.Own_Program));
   begin
      return Result : constant Boolean :=
        (Secret = "" or else Secret_Is_Ready)
        and then ((Companion /= "" and then Started (Companion))
                  or else Started (if Program = "" then Hostkit.Fs.Own_Program else Program))
      do
         Descriptors.Close (Input);
         Descriptors.Close (Output);
      end return;
   end Start_Helper;

   function Given_Secret return String is
      use type Ada.Streams.Stream_Element_Offset;
      Result : String (1 .. Max_Secret);
      Length : Natural := 0;
      Data   : Ada.Streams.Stream_Element_Array (1 .. Max_Secret);
      Last   : Ada.Streams.Stream_Element_Offset;
   begin
      loop
         case Hostkit.Descriptors.Read (Hostkit.Descriptors.Standard_Input, Data, Last) is
            when Hostkit.Descriptors.Transfer_Ok =>
               for I in Data'First .. Ada.Streams.Stream_Element_Offset'Min (Last, Data'First - 1 + Data'Length) loop
                  exit when Length = Max_Secret;
                  Length := Length + 1;
                  Result (Length) := Character'Val (Data (I));
               end loop;
            when Hostkit.Descriptors.Transfer_End_Of_File =>
               return Result (1 .. Length);
            when Hostkit.Descriptors.Transfer_Interrupted =>
               null;
            when others =>
               raise Ada.Directories.Use_Error;
         end case;
      end loop;
   end Given_Secret;

end Files.Jobs.Helper_Modes;
