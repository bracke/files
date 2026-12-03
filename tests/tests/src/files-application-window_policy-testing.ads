--  What the suite reaches of Files.Application.Window_Policy that is not part of its interface.
package Files.Application.Window_Policy.Testing is

   --  The X of a screen reader's node box in the frame as drawn before
   --  mirroring: the tree a screen reader is given is the shown one, which a
   --  right-to-left (mirrored) layout reflects, while layouts and hit tests
   --  work unmirrored. A box reaching past the frame stays where it is.
   --
   --  @param X The box's left edge as shown.
   --  @param Width The box's width.
   --  @param Frame_Width The frame's width.
   --  @return The box's left edge as drawn.
   function Unmirrored_Node_X (X, Width, Frame_Width : Natural) return Natural;

   --  The wait one window allows.
   --
   --  @param Now The current time.
   --  @param Pending What the window has pending.
   --  @param Limit The wait allowed so far; the longest answer.
   --  @param Prompt The short wait for work that is due now: a running
   --    background paste, or a mouse change whose time has come.
   --  @return Limit, cut to Prompt while a background paste runs or when the
   --    mouse change is already due, and to the time left until it becomes
   --    due otherwise. Never more than Limit, never negative, never raises,
   --    wherever in the clock's range Now and Mouse_Ready lie.
   function Window_Wait
     (Now     : Ada.Real_Time.Time;
      Pending : Window_Pending;
      Limit   : Duration;
      Prompt  : Duration)
      return Duration;

end Files.Application.Window_Policy.Testing;
