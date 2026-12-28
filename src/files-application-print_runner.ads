with Files.Print_Types;

--  The printing the window does not wait for: the printers and page count
--  its print dialog shows, read on a worker, and the jobs, each started at
--  once on a task of its own that waits for the process printing it.
private package Files.Application.Print_Runner is

   --  What a print dialog waits for.
   --  @field Printers The printers there are.
   --  @field Pages How many pages the file takes.
   type Answer is record
      Printers : Files.Print_Types.Printer_List;
      Pages    : Files.Print_Types.Page_Count;
   end record;

   --  Ask for a file's page count and the printers, or take them.
   --
   --  @param Owner The window's key.
   --  @param Path The file.
   --  @param Kind How it is printed.
   --  @param Value The answer once Ready.
   --  @param Ready Whether it is in.
   procedure Poll_Question
     (Owner : Window_Key;
      Path  : String;
      Kind  : Files.Print_Types.Print_Kind;
      Value : out Answer;
      Ready : out Boolean);

   --  Start a window's job the first time it is polled for, and take its
   --  outcome once it has one.
   --
   --  @param Owner The window's key; it has one job at a time.
   --  @param Job The job.
   --  @param Outcome What became of it once Ready.
   --  @param Ready Whether it ended.
   procedure Poll_Job
     (Owner   : Window_Key;
      Job     : Files.Print_Types.Print_Job;
      Outcome : out Files.Print_Types.Print_Outcome;
      Ready   : out Boolean);

   --  Forget a window that closed. A job of its goes on.
   --
   --  @param Owner The window's key.
   procedure Release (Owner : Window_Key);

end Files.Application.Print_Runner;
