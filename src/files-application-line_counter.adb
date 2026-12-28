with Ada.Strings.Unbounded;
with Files.Application.Background_Slots;
with Files.Extra_Info;
with Files.File_System;

package body Files.Application.Line_Counter is
   use Ada.Strings.Unbounded;

   function Count_Lines (Path : String; Stamp : Unbounded_String) return Files.Extra_Info.Info is
      pragma Unreferenced (Stamp);
   begin
      return Files.File_System.Line_Count_Of (Path);
   end Count_Lines;

   function Counted (Lines : Files.Extra_Info.Info) return Boolean is (Lines.Count > 0);

   function No_Count return Files.Extra_Info.Info is (Files.Extra_Info.No_Info);

   package Counter is new Files.Application.Background_Slots
     (Parameters  => Unbounded_String,
      Result      => Files.Extra_Info.Info,
      Work        => Count_Lines,
      Failed      => No_Count,
      Handed_Once => Counted);

   procedure Poll
     (Owner  : Window_Key;
      Path   : String;
      Stamp  : String;
      Count  : out Natural;
      Capped : out Boolean;
      Ready  : out Boolean)
   is
      Lines : Files.Extra_Info.Info;
      Asked : Boolean;
   begin
      Counter.Take (Owner, Path, To_Unbounded_String (Stamp), Lines, Ready, Asked);
      if not Asked then
         Counter.Request (Owner, Path, To_Unbounded_String (Stamp));
      end if;
      Ready := Ready and then Counted (Lines);
      Count := (if Ready then Lines.Count else 0);
      Capped := Ready and then Lines.Capped;
   end Poll;

   procedure Release (Owner : Window_Key) is
   begin
      Counter.Release (Owner);
   end Release;

end Files.Application.Line_Counter;
