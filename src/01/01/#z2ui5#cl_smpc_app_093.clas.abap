" @keywords tabcontainer tab container sap.m editable employee tabs tabcontaineritem label input
" @summary The sap.m.TabContainer allows for working with multiple tabs.
" @origin sap.m.sample.TabContainer - https://sdk.openui5.org/entity/sap.m.TabContainer/sample/sap.m.sample.TabContainer (evidence: live 2026-11-15 - part of a collective run; code changed since)
CLASS /z2ui5/cl_smpc_app_093 DEFINITION PUBLIC.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.

    TYPES:
      BEGIN OF ty_s_emp,
        name         TYPE string,
        modified     TYPE abap_bool,
        empfirstname TYPE string,
        emplastname  TYPE string,
        " SALARY carries no typed binding anywhere - the original binds it into a
        " plain Input over a JSONModel that holds whatever the user types. A packed
        " field cannot: a table cell that fails to convert is swallowed by
        " delta_apply_field's "skip just this cell", so an entry like 1,455.22 was
        " discarded without an error and the browser kept showing it (measured)
        salary       TYPE string,
      END OF ty_s_emp.
    DATA t_employees TYPE STANDARD TABLE OF ty_s_emp WITH EMPTY KEY.

  PROTECTED SECTION.
    DATA client TYPE REF TO /z2ui5/if_client.
    " the tab pending the close confirmation (name + row index), kept across
    " the MessageBox round-trip
    DATA close_name  TYPE string.
    DATA close_index TYPE i.

    METHODS view_display.
    METHODS on_event.
    METHODS model_init.

  PRIVATE SECTION.
ENDCLASS.


CLASS /z2ui5/cl_smpc_app_093 IMPLEMENTATION.

  METHOD /z2ui5/if_app~main.

    me->client = client.
    IF client->check_on_init( ).
      model_init( ).
      view_display( ).
    ELSEIF client->check_on_navigated( ).
      view_display( ).
    ELSEIF client->check_on_event( ).
      on_event( ).
    ENDIF.

  ENDMETHOD.


  METHOD view_display.

    DATA(view) = /z2ui5/cl_ui5_view_builder=>factory( ).

    view->ele( n = `View` ns = `mvc`
        )->a( n = `height`    v = `100%`
        )->a( n = `xmlns:mvc` v = `sap.ui.core.mvc`
        )->a( n = `xmlns`     v = `sap.m`

        )->ele( `TabContainer`
            )->a( n = `items`             v = client->_bind( t_employees )
            )->a( n = `id`                v = `myTabContainer`
            )->a( n = `showAddNewButton`  v = `true`
            )->a( n = `class`             v = `sapUiResponsiveContentPadding sapUiResponsivePadding--header`
            )->a( n = `addNewButtonPress` v = client->_event( `ADD` )
            " itemCloseHandler: oEvent.preventDefault() unconditionally, then a
            " MessageBox.confirm decides - the eBP wire cancels the built-in close
            " and transports the tab name + its row index for the server decision
            )->a( n = `itemClose`         v = client->_event( val    = `CLOSE`
                                                              t_arg  = VALUE #( ( `${$parameters>/item}.getName()` ) ( `${$parameters>/item/oParent}.indexOfItem(${$parameters>/item})` ) )
                                                              s_ctrl = VALUE #( check_prevent_default = abap_true ) )

            )->ele( `items`
                )->ele( `TabContainerItem`
                    )->a( n = `name`     v = `{NAME}`
                    )->a( n = `modified` v = `{MODIFIED}`
                    )->ele( `content`
                        )->tag( `Label`
                            )->a( n = `text` v = `First Name:`
                        )->tag( `Input`
                            )->a( n = `value` v = `{EMPFIRSTNAME}`
                        )->tag( `Label`
                            )->a( n = `text` v = `Last Name:`
                        )->tag( `Input`
                            )->a( n = `value` v = `{EMPLASTNAME}`
                        )->tag( `Label`
                            )->a( n = `text` v = `Salary:`
                        )->tag( `Input`
                            )->a( n = `value`       v = `{SALARY}`
                            )->a( n = `description` v = `EUR`

                    )->end(
                )->end(
            )->end(
        )->end( ).

    client->view_display( view->stringify( ) ).

  ENDMETHOD.


  METHOD on_event.

    CASE client->get_event( ).
      WHEN `ADD`.
        " addNewButtonPressHandler: add a new, empty employee tab
        INSERT VALUE #( name = `New employee` modified = abap_false ) INTO TABLE t_employees.
      WHEN `CLOSE`.
        " itemCloseHandler: confirm before closing; the answer comes back as
        " the CLOSE_DECIDE event's action argument
        close_name  = client->get_event_arg( ).
        close_index = client->get_event_arg( 2 ).
        client->message_box_display( text    = |Do you want to close the tab '{ close_name }'?|
                                     type    = `confirm`
                                     onclose = `CLOSE_DECIDE` ).

      WHEN `CLOSE_DECIDE`.
        " OK removes the tab row (the bound-aggregation form of removeItem)
        IF client->get_event_arg( ) = `OK`.
          IF close_index >= 0 AND close_index < lines( t_employees ).
            DELETE t_employees INDEX close_index + 1.
          ENDIF.
          client->message_toast_display( text = |Item closed: { close_name }| duration = `500` ).
        ELSE.
          client->message_toast_display( text = |Item close canceled: { close_name }| duration = `500` ).
        ENDIF.
    ENDCASE.

  ENDMETHOD.


  METHOD model_init.

    t_employees = VALUE #(
      " the seeds are the digits UI5 renders today: the packed field serialized as a
      " JSON NUMBER, so 1189.00 reached the browser as 1189 - and the original's
      " salary: 1189.00 is likewise the JS number 1189, so both render 1189
      ( name = `Jean Doe`       empfirstname = `Jean`     emplastname = `Doe`     salary = `1455.22` )
      ( name = `John Smith`     empfirstname = `John`     emplastname = `Smith`   salary = `1390.77` modified = abap_true )
      ( name = `Particia Clark` empfirstname = `Particia` emplastname = `Clark`   salary = `1189` )
      ( name = `Tim McAfeed`    empfirstname = `Tim`      emplastname = `McAfeed` salary = `1235.37` ) ).

  ENDMETHOD.

ENDCLASS.
