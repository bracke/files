with System;
with A11ykit.Provider;

with Files.Rendering;

with A11ykit.Tree;

--  Accessibility bridge for exporting render accessibility nodes.
package Files.Application.Accessibility is

   --  Begin and end the application's host screen-reader lifetime. Native
   --  providers defer registration until Publish supplies the first root tree.
   --
   --  Both are idempotent and no-ops on an unsupported host. Stop forgets
   --  every window: one that closes or draws after it does not register the
   --  application again (until Start).
   procedure Start;
   procedure Stop;

   --  Answer the screen reader for Window through its native handle (an
   --  HWND, an NSWindow), the window the host's screen reader looks at. A
   --  no-op where the host needs no window.
   --
   --  @param Window The files window.
   --  @param Native Its native handle.
   procedure Attach_Window (Window : Window_Key; Native : System.Address);

   --  A key no other window has had.
   --
   --  @return The new key.
   function New_Window_Key return Window_Key;

   --  Publish a window's frame as that window's part of the application's
   --  accessibility tree, which holds every open window. On Linux, Windows,
   --  and macOS the a11y provider attempts native registration and
   --  publication; when the host service is unavailable it still validates
   --  the semantic tree through the toolkit's fallback backend.
   --
   --  @param Window The window the frame was drawn for.
   --  @param Frame Render frame containing accessibility nodes.
   procedure Publish (Window : Window_Key; Frame : Files.Rendering.Frame_Commands);

   --  Take a closed window out of the tree.
   --
   --  @param Window The window that closed.
   procedure Forget (Window : Window_Key);

   --  Answer the screen reader's pending queries from the last published
   --  tree. Called on every pass of the event loop: a screen reader asks
   --  whenever it likes, not only when a frame changes.
   procedure Service;

   --  Report which files window has the keyboard focus (0 for none); only a
   --  change reaches the screen reader, as a window (de)activation.
   --
   --  @param Window The focused window, or 0.
   procedure Set_Active (Window : Window_Key);

   --  The oldest thing the screen reader asked files to do, if any: activate
   --  or focus a node of a window's last frame, given by its rectangle in
   --  that window.
   --
   --  @param Window The window the request is for.
   --  @param Item The request.
   --  @return False when none is waiting.
   function Next_Request
     (Window : out Window_Key;
      Item   : out A11ykit.Provider.Request)
      return Boolean;

private

   --  Map the frame's flat accessibility nodes into a hierarchical A11ykit tree
   --  -- the toolkit-neutral form a screen-reader provider consumes -- inferring
   --  the parent/child structure from the nodes' geometry.
   --
   --  @param Frame Render frame containing accessibility nodes.
   --  @return The nodes as an A11ykit.Tree with inferred hierarchy and focus.
   function To_A11ykit_Tree
     (Frame : Files.Rendering.Frame_Commands)
      return A11ykit.Tree.Accessibility_Tree;
   --  How many windows the application's tree holds now.
   --
   --  @return The number of windows published and not forgotten since Stop.
   function Published_Windows return Natural;
   --  How many windows have changed nodes waiting for their quiet interval.
   --
   --  @return The number of windows whose newest nodes are not published yet.
   function Waiting_Windows return Natural;
   --  The window the screen reader is told is active (Set_Active).
   --
   --  @return Its key, or 0 when none is.
   function Active_Window return Window_Key;
   --  How many times a tree has gone to the screen-reader provider since
   --  the program started. It wraps; the suite compares it before and after
   --  a step, to tell a tree published from one dropped or held back.
   --
   --  @return The wrapping count of trees handed to the provider.
   function Provider_Publishes return Natural;
   --  Publish as though no assistive technology listened, whatever the host
   --  says: the quiet interval is what the suite checks, and a client
   --  listening on the test host (any UI Automation client on Windows)
   --  would otherwise publish every change at once.
   --
   --  @param Ignore True to ignore listeners until called again with False.
   procedure Ignore_Listeners (Ignore : Boolean);

   --  Move every window's last publish time by By (negative: into the
   --  past), as though that much time had passed the other way: the suite
   --  checks the quiet interval without waiting it out or racing it.
   --
   --  @param By How far to move the times.
   procedure Shift_Publish_Times (By : Duration);

end Files.Application.Accessibility;
