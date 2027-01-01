with Files.Types;
with Hostkit.Spawn;

--  The helper processes files starts from its own program, and the flag that
--  says which one a process is. Launch sites and the dispatcher
--  (Files.Job_Drivers.Helpers) both spell a mode through Flag, so the two cannot
--  drift apart by a typo; every launch goes through Start_Helper.
package Files.Jobs.Helper_Modes is

   type Helper_Mode is (Transfer, Operation, Refresh, Watch, Folder_Size, Scavenge, Cleanup);

   --  @param Mode A helper mode.
   --  @return The command-line flag that starts it.
   function Flag (Mode : Helper_Mode) return String is
     (case Mode is
         when Transfer    => "--files-transfer",
         when Operation   => "--files-operation",
         when Refresh     => "--files-refresh",
         when Watch       => "--files-watch",
         when Folder_Size => "--files-folder-size",
         when Scavenge    => "--files-scavenge",
         when Cleanup     => "--files-cleanup");

   --  The longest secret handed to a helper: what every pipe takes at once.
   Max_Secret : constant := 4_096;

   --  The mode a command-line flag starts, if it names one.
   --
   --  @param Argument A command-line argument.
   --  @param Found Set True when Argument is a helper flag.
   --  @return Its mode, when Found.
   function Mode_Of (Argument : String; Found : out Boolean) return Helper_Mode;

   --  Start a helper process: Program (this program when "") with Arguments,
   --  whose first is the helper's flag, and nothing inherited beyond the
   --  defaults.
   --
   --  @param Arguments The helper flag, then its own arguments.
   --  @param Child The started process, when this returns True.
   --  @param Program The program to start; "" for this one, as it is running
   --  even when its file was replaced since (Hostkit.Fs.Own_Program) -- or,
   --  for a folder watch, the watch's own program where it is installed.
   --  @param Secret What is handed over through a pipe as the child's standard
   --  input (Given_Secret), and so is never on a disk; "" for none.
   --  @return True when the process started.
   function Start_Helper
     (Arguments : Files.Types.String_Vectors.Vector;
      Child     : out Hostkit.Spawn.Process_Handle;
      Program   : String := "";
      Secret    : String := "") return Boolean
     with Pre => Secret'Length <= Max_Secret;

   --  Read what Start_Helper's Secret handed this process.
   --
   --  @return The secret; raises Use_Error when it cannot be read.
   function Given_Secret return String;

private

   --  The program that is a mode's helper and nothing else, beside this one.
   --  Only the folder watch has one (files-watch, Files.Watch_Main): it runs
   --  as long as its window, where files itself would take some 20 MB.
   --
   --  @param Mode_Flag The flag the helper is started with.
   --  @param Own_Executable This program's file (Hostkit.Fs.Own_Executable).
   --  @param Own_Program What starts this very program again
   --    (Hostkit.Fs.Own_Program). It differs from its file once that was
   --    replaced: what lies beside it is then another version's.
   --  @return Its full path, or "" when this program is to do the work.
   function Companion_Program (Mode_Flag, Own_Executable, Own_Program : String) return String;

end Files.Jobs.Helper_Modes;
