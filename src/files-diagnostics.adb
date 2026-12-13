with Guikit.Error_Log;
with Files.Environment;
with Ada.Strings.Unbounded;
with Ada.Text_IO;

package body Files.Diagnostics is

   procedure Note
     (Occurrence : Ada.Exceptions.Exception_Occurrence;
      Where      : String) is
   begin
      if Files.Environment.Is_Set ("FILES_DIAGNOSTICS") then
         Ada.Text_IO.Put_Line
           (Ada.Text_IO.Standard_Error,
            --  A developer trace, not prose: a fixed marker for grep.
            "files-diagnostics" & ':' & ' ' & Where & ':' & ' '
            & Ada.Exceptions.Exception_Information (Occurrence));
      end if;
   exception
      --  A trace must never turn a tolerated failure into a new one.
      when others =>
         null;
   end Note;

   --  Callbacks from the window system may run on another task.
   protected Loop_Counter is
      procedure Add;
      procedure Remove (Taken : Natural);
      function Value return Natural;
   private
      Count : Natural := 0;
   end Loop_Counter;

   protected body Loop_Counter is
      procedure Add is
      begin
         if Count < Natural'Last then
            Count := Count + 1;
         end if;
      end Add;

      procedure Remove (Taken : Natural) is
      begin
         Count := Count - Natural'Min (Taken, Count);
      end Remove;

      function Value return Natural is (Count);
   end Loop_Counter;

   --  The log's words for an event-loop failure, in the user's language: set
   --  once by Files.Main before any window opens (this unit is below the
   --  catalogue, so it is handed them). The log is only open once Files.Main
   --  has run, so a run that never set them writes nothing with them.
   protected Log_Texts is
      procedure Set (Failed : String; Quiet : String);
      function Failed return String;
      function Quiet return String;
   private
      Failed_Text : Ada.Strings.Unbounded.Unbounded_String;
      Quiet_Text  : Ada.Strings.Unbounded.Unbounded_String;
   end Log_Texts;

   protected body Log_Texts is
      procedure Set (Failed : String; Quiet : String) is
      begin
         Failed_Text := Ada.Strings.Unbounded.To_Unbounded_String (Failed);
         Quiet_Text  := Ada.Strings.Unbounded.To_Unbounded_String (Quiet);
      end Set;

      function Failed return String is (Ada.Strings.Unbounded.To_String (Failed_Text));
      function Quiet return String is (Ada.Strings.Unbounded.To_String (Quiet_Text));
   end Log_Texts;

   procedure Set_Log_Texts (Failed : String; Quiet : String) is
   begin
      Log_Texts.Set (Failed, Quiet);
   end Set_Log_Texts;

   --  How many event-loop failures one run writes to the error log: a pass
   --  that fails every frame would otherwise fill it in seconds.
   Logged_Event_Loop_Failures : constant := 20;

   procedure Note_Event_Loop (Occurrence : Ada.Exceptions.Exception_Occurrence) is
   begin
      Loop_Counter.Add;
      Note (Occurrence, "Files.Application.Windows");
      --  Unlike the failures Note traces, one here is a real fault -- a window
      --  left undrawn -- so it is logged whether or not FILES_DIAGNOSTICS is set.
      if Loop_Counter.Value <= Logged_Event_Loop_Failures then
         Guikit.Error_Log.Write_Exception (Occurrence, Log_Texts.Failed);
         if Loop_Counter.Value = Logged_Event_Loop_Failures then
            Guikit.Error_Log.Write (Log_Texts.Quiet);
         end if;
      end if;
   exception
      --  Logging a failure must never become one: the loop carries on, and
      --  the count above is already kept for the smokes and the suite.
      when others =>
         null;
   end Note_Event_Loop;

   function Event_Loop_Failures return Natural is (Loop_Counter.Value);

   procedure Forget_Event_Loop_Failures (Count : Natural) is
   begin
      Loop_Counter.Remove (Count);
   end Forget_Event_Loop_Failures;

   function Tracing return Boolean is (Files.Environment.Is_Set ("FILES_DIAGNOSTICS"));

   procedure Trace (Where : String; Message : String) is
   begin
      if Tracing then
         Ada.Text_IO.Put_Line
           --  Its own marker: a trace is no failure. CI fails on noted
           --  window-loop exceptions (files-diagnostics: Files.Application.Windows).
           (Ada.Text_IO.Standard_Error, "files-trace" & ':' & ' ' & Where & ':' & ' ' & Message);
      end if;
   exception
      when others =>
         null;
   end Trace;

end Files.Diagnostics;
