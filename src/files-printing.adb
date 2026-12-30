with Ada.Calendar;
with Ada.Command_Line;
with Ada.Streams.Stream_IO;
with Ada.Strings.Fixed;
with Ada.Unchecked_Deallocation;
with Files.Diagnostics;
with Files.Documents;
with Files.File_System.Embedded_Pictures;
with Files.Images;
with Files.IO.Fs_Primitives;
with Files.Name_Parts;
with Guikit.Locales;
with Hostkit;
with Hostkit.Descriptors;
with Hostkit.Fs;
with Hostkit.Host;
with Hostkit.Printing;
with Hostkit.Spawn;
with Hostkit.Spawn.Supervision;

package body Files.Printing is
   use Ada.Streams;
   use Ada.Strings.Unbounded;
   use type Ada.Calendar.Time;
   use type Hostkit.Descriptors.Transfer_Outcome;
   use type Hostkit.Host.Kind;
   use type Hostkit.Spawn.Spawn_Outcome;
   use type Hostkit.Spawn.Wait_State;

   White : constant Stream_Element := 255;

   procedure Free is new Ada.Unchecked_Deallocation (Stream_Element_Array, Byte_Access);

   function Digits_Of (Value : Natural) return String is
     (Ada.Strings.Fixed.Trim (Value'Image, Ada.Strings.Left));

   function Paper_Shape (Locale : String) return Page_Shape is
      Region : constant String := (if Locale'Length >= 3 then Locale (Locale'Last - 2 .. Locale'Last) else "");
      Letter : constant Boolean := Region in "-US" | "-CA" | "-MX" | "-PH" | "-CL" | "-CO" | "-VE";
   begin
      return
        (Width  => (if Letter then 2_550 else 2_480),
         Height => (if Letter then 3_300 else 3_508),
         Dots   => 300,
         Margin => 177);
   end Paper_Shape;

   -------------
   -- Running --
   -------------

   --  Longest wait for a program of the printing system and for a job drawn
   --  by another process, and most of the output kept.
   Most_Seconds : constant Duration := 60.0;
   Most_Drawing : constant Duration := 4.0 * 3_600.0;
   Most_Output  : constant := 65_536;

   function Status_Of
     (Program   : String;
      Arguments : Files.Types.String_Vectors.Vector;
      Patience  : Duration;
      Output    : out Unbounded_String) return Integer
   is
      Ends         : Hostkit.Descriptors.Pipe_Ends;
      With_Options : Hostkit.Spawn.Options;
      Given        : Hostkit.String_Vectors.Vector;
      Child        : Hostkit.Spawn.Process_Handle;
      Status       : Hostkit.Spawn.Status;
      Deadline     : constant Ada.Calendar.Time := Ada.Calendar.Clock + Patience;
      Buffer       : Stream_Element_Array (1 .. 4_096);
      Last         : Stream_Element_Offset;
      Ended        : Boolean := False;
   begin
      Output := Null_Unbounded_String;
      if not Hostkit.Descriptors.Create_Pipe (Ends) then
         return -1;
      elsif Hostkit.Host.Current = Hostkit.Host.Windows
        and then not Hostkit.Descriptors.Set_Inheritable (Ends.Write_End, True)
      then
         --  Windows hands the child the handles named for it and no other.
         --  Elsewhere the child is given its streams as copies, and the pipe
         --  stays closed to every other child: one the window starts
         --  meanwhile would hold it open, and its end never be read.
         Hostkit.Descriptors.Close (Ends.Read_End);
         Hostkit.Descriptors.Close (Ends.Write_End);
         return -1;
      end if;
      for Argument of Arguments loop
         Given.Append (Argument);
      end loop;
      With_Options.Output := Ends.Write_End;
      With_Options.Error_Output := Ends.Write_End;
      if Hostkit.Spawn.Start (Program, Given, With_Options, Child) /= Hostkit.Spawn.Spawn_Ok then
         Hostkit.Descriptors.Close (Ends.Read_End);
         Hostkit.Descriptors.Close (Ends.Write_End);
         return -1;
      end if;
      Hostkit.Descriptors.Close (Ends.Write_End);
      while not Ended and then Ada.Calendar.Clock < Deadline loop
         if Hostkit.Descriptors.Wait_Readable (Ends.Read_End, 500) then
            if Hostkit.Descriptors.Read (Ends.Read_End, Buffer, Last) = Hostkit.Descriptors.Transfer_Ok then
               for Byte of Buffer (Buffer'First .. Last) loop
                  if Length (Output) < Most_Output then
                     Append (Output, Character'Val (Byte));
                  end if;
               end loop;
            else
               Ended := True;
            end if;
         end if;
      end loop;
      Hostkit.Descriptors.Close (Ends.Read_End);
      declare
         --  One that hangs, waiting for a printer server that does not answer.
         Stopped : constant Boolean := Ended or else Hostkit.Spawn.Supervision.Stop_Now (Child);
         Waited  : constant Boolean :=
           Stopped and then Hostkit.Spawn.Wait (Child, Hostkit.Spawn.Wait_Block, Status);
      begin
         Hostkit.Spawn.Release (Child);
         return
           (if Ended and then Waited and then Status.State = Hostkit.Spawn.Wait_Exited then Status.Exit_Code else -1);
      end;
   end Status_Of;

   --  Whether a program of the printing system did what it was asked.
   function Run
     (Program : String; Arguments : Files.Types.String_Vectors.Vector; Output : out Unbounded_String) return Boolean
   is (Status_Of (Program, Arguments, Patience => Most_Seconds, Output => Output) = 0);

   function Printers_In (Listed : String; Default_Line : String) return Printer_List is
      Marker : constant String := "system default destination: ";
      Found  : Printer_List;
      Chosen : Unbounded_String;

      --  Visit each line that holds something, without the blanks around it.
      procedure Each_Line (Text : String; Visit : not null access procedure (Line : String)) is
         First : Positive := Text'First;

         procedure End_At (Last : Natural) is
            Line : constant String := Ada.Strings.Fixed.Trim (Text (First .. Last), Ada.Strings.Both);
         begin
            if Line /= "" then
               Visit (Line);
            end if;
            First := Last + 2;
         end End_At;
      begin
         for Index in Text'Range loop
            if Text (Index) = ASCII.LF then
               End_At (Index - 1);
            end if;
         end loop;
         if First <= Text'Last then
            End_At (Text'Last);
         end if;
      end Each_Line;

      procedure Add (Line : String) is
      begin
         if not Found.Names.Contains (To_Unbounded_String (Line)) then
            Found.Names.Append (To_Unbounded_String (Line));
         end if;
      end Add;

      procedure Look (Line : String) is
      begin
         if Line'Length > Marker'Length and then Line (Line'First .. Line'First + Marker'Length - 1) = Marker then
            Chosen := To_Unbounded_String (Line (Line'First + Marker'Length .. Line'Last));
         end if;
      end Look;
   begin
      Each_Line (Listed, Add'Access);
      Each_Line (Default_Line, Look'Access);
      if not Found.Names.Is_Empty then
         Found.Default := Natural'Max (1, Found.Names.Find_Index (Chosen));
      end if;
      return Found;
   end Printers_In;

   function Find_Printers return Printer_List is
      Listed, Default : Unbounded_String;
      Option          : Files.Types.String_Vectors.Vector;
      Found           : Printer_List;
   begin
      if Hostkit.Host.Current = Hostkit.Host.Windows then
         for Name of Hostkit.Printing.Printers loop
            Found.Names.Append (Name);
         end loop;
         if not Found.Names.Is_Empty then
            Found.Default :=
              Natural'Max (1, Found.Names.Find_Index (To_Unbounded_String (Hostkit.Printing.Default_Printer)));
         end if;
         return Found;
      end if;
      Option.Append (To_Unbounded_String ("-e"));
      if not Run ("lpstat", Option, Listed) then
         return Found;
      end if;
      --  In the C locale, whose words Printers_In reads.
      Option.Clear;
      for Word of Files.Types.String_Vectors.Vector'
        [To_Unbounded_String ("LC_ALL=C"), To_Unbounded_String ("lpstat"), To_Unbounded_String ("-d")]
      loop
         Option.Append (Word);
      end loop;
      if not Run ("env", Option, Default) then
         Default := Null_Unbounded_String;
      end if;
      return Printers_In (To_String (Listed), To_String (Default));
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.Printing");
         return Found;
   end Find_Printers;

   function Title_Of (Job : Print_Job) return String is (Files.Name_Parts.Leaf_Of (To_String (Job.Path)));

   function Arguments_Of (Job : Print_Job; File : String) return Files.Types.String_Vectors.Vector is
      Result : Files.Types.String_Vectors.Vector;

      procedure Add (Option, Value : String) is
      begin
         Result.Append (To_Unbounded_String (Option));
         Result.Append (To_Unbounded_String (Value));
      end Add;
   begin
      Add ("-d", To_String (Job.Printer));
      Add ("-n", Digits_Of (Job.Copies));
      Add ("-t", Title_Of (Job));
      Add ("-o", (if Job.Two_Sided then "sides=two-sided-long-edge" else "sides=one-sided"));
      Add ("-o", "fit-to-page");
      --  A name beginning with a dash is no option.
      Result.Append (To_Unbounded_String ((if File /= "" and then File (File'First) = '-' then "./" else "") & File));
      return Result;
   end Arguments_Of;

   -----------
   -- Pages --
   -----------

   --  Lay a text out as pages and, unless Emit is null, draw them; Pages is
   --  how many there are, and Total what a page's head says there are.
   procedure Text_Pages
     (Path    : String;
      Title   : String;
      Shape   : Page_Shape;
      Total   : Natural;
      Emit    : access function (Pixels : Stream_Element_Array) return Boolean;
      Pages   : out Natural;
      Outcome : out Print_Outcome)
   is separate;

   --  Draw a picture (red, green, blue and alpha bytes) as large as the
   --  page's margins hold, in their middle, turned to stand as the page
   --  does when that suits it better.
   procedure Place
     (Picture : Files.Images.Decoded_Image; Shape : Page_Shape; Margin : Natural; Page : in out Stream_Element_Array)
   is separate;

   --  An image, or a document's pages on Windows, each on a page of its own.
   procedure Picture_Pages
     (Job     : Print_Job;
      Shape   : Page_Shape;
      Emit    : not null access function (Pixels : Stream_Element_Array) return Boolean;
      Outcome : out Print_Outcome)
   is
      Page : Byte_Access := new Stream_Element_Array (1 .. Stream_Element_Offset (Shape.Width * Shape.Height * 3));

      --  One picture, drawn and handed on.
      procedure Print_One (Picture : Files.Images.Decoded_Image; Margin : Natural) is
      begin
         if not Picture.Available or else Picture.Width = 0 or else Picture.Height = 0 then
            Outcome := Print_Unreadable;
            return;
         end if;
         Page.all := [others => White];
         Place (Picture, Shape, Margin, Page.all);
         Outcome := (if Emit (Page.all) then Print_Accepted else Print_Refused);
      end Print_One;

      Count : Natural := 1;
      Next  : Positive := 1;
   begin
      if Job.Kind = Image_Print then
         Print_One
           (Files.File_System.Embedded_Pictures.Decode (To_String (Job.Path), Files.Images.Own_Size), Shape.Margin);
      else
         loop
            declare
               Drawn : constant Files.Documents.Page_Image :=
                 Files.Documents.Draw_Page
                   (To_String (Job.Path), Next,
                    Natural'Min (Shape.Width, Files.Documents.Max_Side),
                    Natural'Min (Shape.Height, Files.Documents.Max_Side));
            begin
               Count := Drawn.Page_Count;
               Print_One (Drawn.Image, Margin => 0);
            end;
            exit when Outcome /= Print_Accepted or else Next >= Count;
            Next := Next + 1;
         end loop;
      end if;
      Free (Page);
   exception
      when others =>
         Free (Page);
         raise;
   end Picture_Pages;

   procedure Draw_Pages
     (Job     : Print_Job;
      Shape   : Page_Shape;
      Emit    : not null access function (Pixels : Stream_Element_Array) return Boolean;
      Outcome : out Print_Outcome)
   is
      Total, Drawn : Natural;
      Path         : constant String := To_String (Job.Path);
   begin
      case Job.Kind is
         when Not_Printable =>
            Outcome := Print_Unreadable;
         when Text_Print =>
            Text_Pages (Path, Title_Of (Job), Shape, 0, null, Total, Outcome);
            if Outcome = Print_Accepted then
               Text_Pages (Path, Title_Of (Job), Shape, Total, Emit, Drawn, Outcome);
            end if;
         when Image_Print | Document_Print =>
            Picture_Pages (Job, Shape, Emit, Outcome);
      end case;
   end Draw_Pages;

   function Count_Pages (Path : String; Kind : Print_Kind) return Page_Count is
      Found : Page_Count;
   begin
      case Kind is
         when Not_Printable =>
            null;
         when Text_Print =>
            Text_Pages
              (Path, "", Paper_Shape (Guikit.Locales.System_Locale), 0, null, Found.Pages, Found.Outcome);
            if Found.Outcome /= Print_Accepted then
               Found.Pages := 0;
            end if;
         when Image_Print =>
            Found := (Print_Accepted, 1);
         when Document_Print =>
            --  A document read says how many pages it has with any of them.
            Found.Pages := Files.Documents.Read_Text (Path, First_Page => 1, For_Time => 0.0).Page_Count;
            Found.Outcome := (if Found.Pages > 0 then Print_Accepted else Print_Unreadable);
      end case;
      return Found;
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.Printing");
         return (Print_Unreadable, 0);
   end Count_Pages;

   procedure Write_PDF (Job : Print_Job; Shape : Page_Shape; To : String; Outcome : out Print_Outcome) is separate;

   --------------
   -- Printing --
   --------------

   --  Through lp, which has copied the file by the time it ends.
   function Print_By_Lp (Job : Print_Job) return Print_Outcome is
      Folder  : Unbounded_String;
      Output  : Unbounded_String;
      Outcome : Print_Outcome := Print_Refused;

      procedure Remove_Folder is
      begin
         if Folder /= Null_Unbounded_String then
            Files.IO.Fs_Primitives.Delete_Tree (To_String (Folder));
         end if;
      exception
         when Swallowed : others =>
            Files.Diagnostics.Note (Swallowed, "Files.Printing");
      end Remove_Folder;
   begin
      if Job.Kind = Document_Print then
         return
           (if Files.IO.Fs_Primitives.Entry_Is_Absent (To_String (Job.Path)) then Print_Unreadable
            elsif Run ("lp", Arguments_Of (Job, To_String (Job.Path)), Output) then Print_Accepted
            else Print_Refused);
      end if;
      Folder := To_Unbounded_String (Hostkit.Fs.Create_Temporary_Directory ("files-print"));
      if Folder = Null_Unbounded_String then
         return Print_Refused;
      end if;
      declare
         File : constant String := Hostkit.Fs.Join (To_String (Folder), "pages.pdf");
      begin
         Write_PDF (Job, Paper_Shape (Guikit.Locales.System_Locale), File, Outcome);
         if Outcome = Print_Accepted and then not Run ("lp", Arguments_Of (Job, File), Output) then
            Outcome := Print_Refused;
         end if;
      end;
      Remove_Folder;
      return Outcome;
   exception
      when others =>
         Remove_Folder;
         raise;
   end Print_By_Lp;

   --  Through the printer's own pages, each drawn at most 300 dots an inch.
   function Print_By_Pictures (Job : Print_Job) return Print_Outcome is
      Most_Dots : constant := 300;
      Paper     : Hostkit.Printing.Job;
      Outcome   : Print_Outcome := Print_Refused;
      Shape     : Page_Shape;
      Width, Height, Dots_X, Dots_Y : Natural;

      function Put (Pixels : Stream_Element_Array) return Boolean is
         Page   : Byte_Access := new Stream_Element_Array (1 .. Pixels'Length / 3 * 4);
         Put_At : Stream_Element_Offset := 1;
         Taken  : Boolean;
      begin
         for From in 0 .. Pixels'Length / 3 - 1 loop
            Page (Put_At .. Put_At + 2) :=
              Pixels (Pixels'First + Stream_Element_Offset (From) * 3
                      .. Pixels'First + Stream_Element_Offset (From) * 3 + 2);
            Page (Put_At + 3) := 255;
            Put_At := Put_At + 4;
         end loop;
         Taken := Hostkit.Printing.Put_Page (Paper, Shape.Width, Shape.Height, Page.all);
         Free (Page);
         return Taken;
      end Put;
   begin
      if not Hostkit.Printing.Start
        (To_String (Job.Printer), Title_Of (Job),
         (Copies => Job.Copies,
          Sides  => (if Job.Two_Sided then Hostkit.Printing.Long_Edge else Hostkit.Printing.One_Sided),
          others => <>),
         Paper)
      then
         return Print_Refused;
      end if;
      Hostkit.Printing.Measure (Paper, Width, Height, Dots_X, Dots_Y);
      if Width > 0 and then Height > 0 and then Dots_X > 0 and then Dots_Y > 0 then
         Shape.Dots := Positive'Min (Most_Dots, Positive'Min (Dots_X, Dots_Y));
         Shape.Width := Positive'Max (1, Natural (Float (Width) / Float (Dots_X) * Float (Shape.Dots)));
         Shape.Height := Positive'Max (1, Natural (Float (Height) / Float (Dots_Y) * Float (Shape.Dots)));
         --  What the printer cannot reach is left out of the page already.
         Shape.Margin := Shape.Dots * 2 / 5;
         Draw_Pages (Job, Shape, Put'Access, Outcome);
      end if;
      if Outcome = Print_Accepted then
         return (if Hostkit.Printing.Finish (Paper) then Print_Accepted else Print_Refused);
      end if;
      Hostkit.Printing.Cancel (Paper);
      return Outcome;
   exception
      when others =>
         if Hostkit.Printing.Is_Open (Paper) then
            Hostkit.Printing.Cancel (Paper);
         end if;
         raise;
   end Print_By_Pictures;

   function Print_Here (Job : Print_Job) return Print_Outcome is
   begin
      return
        (if Hostkit.Host.Current = Hostkit.Host.Windows then Print_By_Pictures (Job) else Print_By_Lp (Job));
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.Printing");
         return Print_Refused;
   end Print_Here;

   --  The argument that asks for a print, before Request_Of's others.
   Print_Option : constant String := "--files-print";

   function Request_Of (Job : Print_Job) return Files.Types.String_Vectors.Vector is
      Result : Files.Types.String_Vectors.Vector;
   begin
      Result.Append (To_Unbounded_String (Print_Option));
      Result.Append (To_Unbounded_String (Job.Kind'Image));
      Result.Append (To_Unbounded_String (Digits_Of (Job.Copies)));
      Result.Append (To_Unbounded_String (Job.Two_Sided'Image));
      Result.Append (Job.Printer);
      Result.Append (Job.Path);
      return Result;
   end Request_Of;

   function Job_Of (Arguments : Files.Types.String_Vectors.Vector) return Print_Job is
   begin
      if Natural (Arguments.Length) /= 6 or else Arguments (1) /= Print_Option then
         return (others => <>);
      end if;
      return
        (Kind      => Print_Kind'Value (To_String (Arguments (2))),
         Copies    => Positive'Value (To_String (Arguments (3))),
         Two_Sided => Boolean'Value (To_String (Arguments (4))),
         Printer   => Arguments (5),
         Path      => Arguments (6));
   exception
      when Constraint_Error =>
         return (others => <>);
   end Job_Of;

   --  The exit status an outcome is told by; a crash's 1 is none of them.
   function Status_For (Outcome : Print_Outcome) return Natural is
     (case Outcome is
         when Print_Accepted   => 0,
         when Print_Unreadable => 3,
         when Print_Too_Long   => 4,
         when Print_Refused    => 5);

   function Print (Job : Print_Job) return Print_Outcome is
      Output : Unbounded_String;
      Status : constant Integer :=
        Status_Of
          (Hostkit.Fs.Own_Program, Request_Of (Job), Patience => Most_Drawing, Output => Output);
   begin
      for Outcome in Print_Outcome loop
         if Status_For (Outcome) = Status then
            return Outcome;
         end if;
      end loop;
      return Print_Refused;
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.Printing");
         return Print_Refused;
   end Print;

   function Run_If_Requested return Boolean is
      Arguments : Files.Types.String_Vectors.Vector;
   begin
      if Ada.Command_Line.Argument_Count = 0 or else Ada.Command_Line.Argument (1) /= Print_Option then
         return False;
      end if;
      for Index in 1 .. Ada.Command_Line.Argument_Count loop
         Arguments.Append (To_Unbounded_String (Ada.Command_Line.Argument (Index)));
      end loop;
      Ada.Command_Line.Set_Exit_Status
        (Ada.Command_Line.Exit_Status (Status_For (Print_Here (Job_Of (Arguments)))));
      return True;
   end Run_If_Requested;

end Files.Printing;
