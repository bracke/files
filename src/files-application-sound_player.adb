with Ada.Containers.Ordered_Maps;
with Ada.Strings.Unbounded;
with Audiolib.Playback;
with Files.Diagnostics;

package body Files.Application.Sound_Player is
   use Ada.Strings.Unbounded;
   use Files.Sound_Types;
   use type Audiolib.Frame_Count;
   use type Audiolib.Status_Code;

   --  How often the player looks for an order and says how far it has got.
   Turn : constant Duration := 0.02;

   --  How long audiolib's player may take to obey a seek: until then it says
   --  the place it was at.
   Settling : constant Duration := 0.03;

   package Order_Maps is new Ada.Containers.Ordered_Maps (Window_Key, Sound_Order);

   --  What the windows and the playing task share.
   protected Desk is
      procedure Put (Owner : Window_Key; Order : Sound_Order; Report : out Sound_Report);
      procedure Forget (Owner : Window_Key);

      --  The order to carry out now: Fresh when it was not taken before.
      procedure Take (Fresh : out Boolean; Owner : out Window_Key; Order : out Sound_Order);

      --  What became of the order taken last; dropped once there is another.
      procedure Note (State : Sound_State; Position : Natural);

      function Waiting return Boolean;
   private
      --  Every window's last order, so that one is carried out once.
      Orders  : Order_Maps.Map;
      --  The window whose sound is the player's, 0 for none, what it asked
      --  for, and whether the player has yet to look at that.
      Current : Window_Key := 0;
      Now     : Sound_Order;
      Is_New  : Boolean := False;
      Said    : Sound_Report;
   end Desk;

   protected body Desk is
      procedure Put (Owner : Window_Key; Order : Sound_Order; Report : out Sound_Report) is
         Place : constant Order_Maps.Cursor := Orders.Find (Owner);
         Known : constant Boolean :=
           Order_Maps.Has_Element (Place)
           and then Orders (Place).Serial = Order.Serial
           and then Orders (Place).Path = Order.Path;
      begin
         if not Known then
            Orders.Include (Owner, Order);
            if Order.Playing or else Owner = Current then
               Current := Owner;
               Now := Order;
               Is_New := True;
               Said := (Serial => Order.Serial, State => Starting, Position => Order.From);
            end if;
         end if;
         Report := (if Owner = Current then Said else (Serial => Order.Serial, State => Silent, Position => 0));
      end Put;

      procedure Forget (Owner : Window_Key) is
      begin
         Orders.Exclude (Owner);
         if Owner = Current then
            Current := 0;
            Now := (others => <>);
            Is_New := True;
         end if;
      end Forget;

      procedure Take (Fresh : out Boolean; Owner : out Window_Key; Order : out Sound_Order) is
      begin
         Fresh := Is_New;
         Owner := Current;
         Order := Now;
         Is_New := False;
      end Take;

      procedure Note (State : Sound_State; Position : Natural) is
      begin
         if not Is_New and then Current /= 0 then
            Said := (Serial => Now.Serial, State => State, Position => Position);
         end if;
      end Note;

      function Waiting return Boolean is (Is_New);
   end Desk;

   --  The gain a volume is: as loudness is heard, half way is half as loud.
   function Gain_Of (Volume : Volume_Percent) return Long_Float is
     ((Long_Float (Volume) / Long_Float (Full_Volume)) ** 2);

   --  Play what is ordered until it ends or nothing is to be heard.
   procedure Play is
      Sound  : Audiolib.Playback.Player;
      Owner  : Window_Key;
      Order  : Sound_Order;
      Fresh  : Boolean;
      --  The sound open, and the place it was last moved to.
      Opened : Boolean := False;
      Of_Key : Window_Key := 0;
      Path   : Unbounded_String;
      Seeks  : Natural := 0;

      procedure Go_To (Position : Natural) is
      begin
         Audiolib.Playback.Seek
           (Sound,
            Audiolib.Frame_Count (Position) * Audiolib.Frame_Count (Audiolib.Playback.Sample_Rate (Sound)) / 1_000);
         delay Settling;
      end Go_To;

      --  Open the file ordered and have it heard from where it was; silent
      --  until it is there.
      procedure Begin_Sound is
         Status : Audiolib.Status_Code;
      begin
         Audiolib.Playback.Set_Volume (Sound, (if Order.From = 0 then Gain_Of (Order.Volume) else 0.0));
         --  Counted as a read: a file of a host gone silent holds up no end.
         Reader_Work.Start_Read;
         begin
            Audiolib.Playback.Play_File (Sound, To_String (Order.Path), Status, Name_Shown => "files");
         exception
            when others =>
               Reader_Work.End_Read;
               raise;
         end;
         Reader_Work.End_Read;
         Opened := Status = Audiolib.Ok;
         Of_Key := Owner;
         Path := Order.Path;
         if Opened and then Order.From > 0 then
            Go_To (Order.From);
            Audiolib.Playback.Set_Volume (Sound, Gain_Of (Order.Volume));
         end if;
      end Begin_Sound;

      function Position return Natural is
         Rate : constant Audiolib.Frame_Count := Audiolib.Frame_Count (Audiolib.Playback.Sample_Rate (Sound));
      begin
         return
           (if Rate = 0 then 0
            else Natural
              (Audiolib.Frame_Count'Min
                 (Audiolib.Playback.Position (Sound) * 1_000 / Rate, Audiolib.Frame_Count (Natural'Last))));
      end Position;
   begin
      loop
         Desk.Take (Fresh, Owner, Order);
         if Fresh then
            exit when not Order.Playing;
            if not Opened or else Owner /= Of_Key or else Path /= Order.Path then
               Begin_Sound;
            else
               Audiolib.Playback.Set_Volume (Sound, Gain_Of (Order.Volume));
               if Seeks /= Order.Seeks then
                  Go_To (Order.From);
               end if;
            end if;
            Seeks := Order.Seeks;
         end if;
         case Audiolib.Playback.State (Sound) is
            when Audiolib.Playback.Playing | Audiolib.Playback.Paused =>
               Desk.Note (Sounding, Position);
            when Audiolib.Playback.Ended =>
               Desk.Note (Ended, 0);
               exit;
            when Audiolib.Playback.Idle | Audiolib.Playback.Failed =>
               Desk.Note (Failed, 0);
               exit;
         end case;
         delay Turn;
      end loop;
      Audiolib.Playback.Stop (Sound);
   end Play;

   task Worker is
      entry Wake;
   end Worker;

   task body Worker is
   begin
      loop
         select
            accept Wake;
         or
            terminate;
         end select;
         while Desk.Waiting loop
            begin
               Play;
            exception
               when Swallowed : others =>
                  Files.Diagnostics.Note (Swallowed, "Files.Application.Sound_Player");
                  Desk.Note (Failed, 0);
            end;
         end loop;
      end loop;
   end Worker;

   --  Wake the task where it waits; one that plays looks by itself. A wake-up
   --  missed as it returns to waiting is made up for by the next poll.
   procedure Kick is
   begin
      if Desk.Waiting then
         select
            Worker.Wake;
         else
            null;
         end select;
      end if;
   end Kick;

   procedure Follow
     (Owner  : Window_Key;
      Order  : Sound_Order;
      Report : out Sound_Report) is
   begin
      Report := (others => <>);
      if Order.Serial > 0 then
         Desk.Put (Owner, Order, Report);
         Kick;
      end if;
   end Follow;

   procedure Release (Owner : Window_Key) is
   begin
      Desk.Forget (Owner);
      Kick;
   end Release;

end Files.Application.Sound_Player;
