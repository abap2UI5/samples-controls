" @keywords menu sap.m shown another openby vbox button menuitem
" @summary This control is used to show a menu in both desktop and mobile.
" @origin sap.m.sample.Menu - https://sdk.openui5.org/entity/sap.m.Menu/sample/sap.m.sample.Menu (evidence: live 2026-07-22 - run in a system; code changed since)
CLASS /z2ui5/cl_smpc_app_060 DEFINITION PUBLIC.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.

  PROTECTED SECTION.
    DATA client TYPE REF TO /z2ui5/if_client.

    METHODS view_display.

  PRIVATE SECTION.
ENDCLASS.


CLASS /z2ui5/cl_smpc_app_060 IMPLEMENTATION.

  METHOD /z2ui5/if_app~main.

    me->client = client.
    IF client->check_on_navigated( ) IS NOT INITIAL.
      view_display( ).
    ENDIF.

  ENDMETHOD.


  METHOD view_display.

    DATA view TYPE REF TO /z2ui5/cl_ui5_view_builder.
    DATA temp1 TYPE string_table.
    DATA temp2 TYPE string_table.
    view = /z2ui5/cl_ui5_view_builder=>factory( ).

    CLEAR temp1.
    INSERT `theMenu` INTO TABLE temp1.
    INSERT `toggleBy` INTO TABLE temp1.
    INSERT `$event.getSource().getId()` INTO TABLE temp1.
    CLEAR temp2.
    INSERT `MESSAGE_TOAST` INTO TABLE temp2.
    INSERT `show` INTO TABLE temp2.
    INSERT `Action triggered on item: {0}` INTO TABLE temp2.
    INSERT `${$parameters>/item}.getText()` INTO TABLE temp2.
    view->ele( n = `View` ns = `mvc`
        )->a( n = `xmlns:mvc` v = `sap.ui.core.mvc`
        )->a( n = `xmlns`     v = `sap.m`

        )->ele( `VBox`
            )->a( n = `class` v = `sapUiSmallMargin`

            )->ele( `Button`
                )->a( n = `id`           v = `button`
                )->a( n = `text`         v = `Open Menu`
                )->a( n = `ariaHasPopup` v = `Menu`
                " toggle the menu anchored to the pressed button, roundtrip-free
                " (1:1 with the sample's client-side isOpen()/openBy/close)
                )->a( n = `press`        v = client->follow_up_action( val   = client->cs_event-control_by_id
                                                                       t_arg = temp1 )

                )->ele( `dependents`
                    )->ele( `Menu`
                        )->a( n = `id`           v = `theMenu`
                        " compose the toast on the frontend, roundtrip-free - {0} is
                        " filled by the client-resolved item text. The sample builds
                        " that text by walking the item's parent chain, not by asking
                        " the item alone; on this UI5 release its own loop stops at the
                        " internal MenuWrapper too, so both print the leaf text (the
                        " sidecar carries the measurement)
                        )->a( n = `itemSelected` v = client->follow_up_action( val   = client->cs_event-control_global
                                                                               t_arg = temp2 )

                        )->tag( `MenuItem`
                            )->a( n = `text` v = `Hide Existing Sites`
                        )->tag( `MenuItem`
                            )->a( n = `text` v = `Simulate Visitor Traffic`
                        )->ele( `MenuItem`
                            )->a( n = `text` v = `Create New Site`

                            )->ele( `items`
                                )->tag( `MenuItem`
                                    )->a( n = `text` v = `Official Store`
                                )->tag( `MenuItem`
                                    )->a( n = `text` v = `Partner Store`
                                )->tag( `MenuItem`
                                    )->a( n = `text` v = `Franchise Store`
                                )->tag( `MenuItem`
                                    )->a( n = `text` v = `Temporary Store`
                                )->tag( `MenuItem`
                                    )->a( n = `text` v = `Other`

                            )->end(
                        )->end(
                        )->tag( `MenuItem`
                            )->a( n = `text` v = `Export Map`

                    )->end(
                )->end(
            )->end(
        )->end( ).

    client->view_display( view->stringify( ) ).

  ENDMETHOD.

ENDCLASS.
