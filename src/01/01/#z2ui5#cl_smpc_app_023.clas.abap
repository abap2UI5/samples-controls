" @keywords feedcontent feed content sap.m displays tile containing text
" @summary Shows the tile containing the text of the feed, a subheader, and a numeric value.
" @origin sap.m.sample.FeedContent - https://sdk.openui5.org/entity/sap.m.FeedContent/sample/sap.m.sample.FeedContent (evidence: live 2026-07-20 - run in a system; code changed since)
CLASS /z2ui5/cl_smpc_app_023 DEFINITION PUBLIC.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.

  PROTECTED SECTION.
    DATA client TYPE REF TO /z2ui5/if_client.

    METHODS view_display.

  PRIVATE SECTION.
ENDCLASS.


CLASS /z2ui5/cl_smpc_app_023 IMPLEMENTATION.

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
    INSERT `MESSAGE_TOAST` INTO TABLE temp1.
    INSERT `show` INTO TABLE temp1.
    INSERT `The feed content is pressed.` INTO TABLE temp1.
    CLEAR temp2.
    INSERT `MESSAGE_TOAST` INTO TABLE temp2.
    INSERT `show` INTO TABLE temp2.
    INSERT `The feed content is pressed.` INTO TABLE temp2.
    view->ele( n = `View` ns = `mvc`
        )->a( n = `xmlns`     v = `sap.m`
        )->a( n = `xmlns:mvc` v = `sap.ui.core.mvc`

        )->tag( `FeedContent`
            )->a( n = `contentText` v = `@@notify Great outcome of the Presentation today. The new functionality and the new design was well received.`
            )->a( n = `subheader`   v = `about 1 minute ago in Computer Market`
            )->a( n = `class`       v = `sapUiSmallMargin`
            )->a( n = `press`       v = client->follow_up_action( val   = client->cs_event-control_global
                                                                  t_arg = temp1 )
        )->tag( `FeedContent`
            )->a( n = `contentText` v = `@@notify Great outcome of the Presentation today. The new functionality and the new design was well received.`
            )->a( n = `subheader`   v = `about 1 minute ago in Computer Market`
            )->a( n = `value`       v = `999`
            )->a( n = `class`       v = `sapUiSmallMargin`
            )->a( n = `press`       v = client->follow_up_action( val   = client->cs_event-control_global
                                                                  t_arg = temp2 ) ).

    client->view_display( view->stringify( ) ).

  ENDMETHOD.

ENDCLASS.
