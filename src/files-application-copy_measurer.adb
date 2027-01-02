with Ada.Directories;
with Ada.Real_Time;
with Ada.Strings.Unbounded;
with Files.Application.Background_Slots;
with Files.File_System;
with Files.File_System_Types;
with Files.IO.Fs_Primitives;
with Files.Timing;
with Hostkit.Fs;

package body Files.Application.Copy_Measurer is
   use Ada.Strings.Unbounded;

   --  A paste over before its sources are measured leaves the worker walking:
   --  not for longer than this.
   Longest : constant Ada.Real_Time.Time_Span := Ada.Real_Time.Seconds (30);

   Takes_Too_Long : exception;

   function Measured (Path : String; Sources : Files.Types.String_Vectors.Vector) return Long_Long_Integer is
      pragma Unreferenced (Path);
      Begun : constant Ada.Real_Time.Time := Ada.Real_Time.Clock;
      Total : Long_Long_Integer := 0;

      procedure Look_At_Clock (So_Far : Files.File_System_Types.Directory_Size_Result) is
         pragma Unreferenced (So_Far);
      begin
         if Files.Timing.Elapsed (Ada.Real_Time.Clock, Begun, Longest) then
            raise Takes_Too_Long;
         end if;
      end Look_At_Clock;
   begin
      for Source of Sources loop
         declare
            Name : constant String := To_String (Source);
         begin
            --  A link is copied as the link it is.
            --  refusal-safe: one that is not seen adds nothing to a number that is only shown.
            if Hostkit.Fs.Is_Link (Name) or else not Files.IO.Fs_Primitives.Entry_Exists (Name) then
               null;
            elsif Ada.Directories."=" (Files.IO.Fs_Primitives.Kind (Name), Ada.Directories.Directory) then
               Total := Total + Files.File_System.Directory_Size
                 (Name, On_Progress => Look_At_Clock'Access).Total_Bytes;
            else
               Total := Total + Long_Long_Integer (Files.IO.Fs_Primitives.Size (Name));
            end if;
            Look_At_Clock ((others => <>));
         end;
      end loop;
      return Total;
   end Measured;

   function Unknown return Long_Long_Integer is (0);

   function Always (Value : Long_Long_Integer) return Boolean is
      pragma Unreferenced (Value);
   begin
      return True;
   end Always;

   package Measurer is new Files.Application.Background_Slots
     (Parameters  => Files.Types.String_Vectors.Vector,
      Result      => Long_Long_Integer,
      Work        => Measured,
      Failed      => Unknown,
      Handed_Once => Always,
      "="         => Files.Types.String_Vectors."=");

   procedure Poll
     (Owner   : Window_Key;
      Sources : Files.Types.String_Vectors.Vector;
      Bytes   : out Long_Long_Integer;
      Ready   : out Boolean)
   is
      First : constant String := To_String (Sources.First_Element);
      Asked : Boolean;
   begin
      Measurer.Take (Owner, First, Sources, Bytes, Ready, Asked);
      if not Asked then
         Measurer.Request (Owner, First, Sources);
      end if;
   end Poll;

   procedure Release (Owner : Window_Key) is
   begin
      Measurer.Release (Owner);
   end Release;

end Files.Application.Copy_Measurer;
